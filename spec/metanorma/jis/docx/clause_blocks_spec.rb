# frozen_string_literal: true

require "spec_helper"
require "tmpdir"
require_relative "../../../support/docx_structure"

# Exercise the registry with the model classes produced by presentation XML.
# rubocop:disable-next RSpec/SpecFilePathFormat
RSpec.describe Metanorma::Jis::Docx::Walker do
  let(:resolver) { Metanorma::Jis::Docx::StyleResolver.new }
  let(:doc) { Uniword::Builder::DocumentBuilder.new }
  let(:walker) { described_class.new(doc: doc, resolver: resolver) }

  def document(blocks, annex = "")
    <<~XML
      <jis-standard xmlns="https://www.metanorma.org/ns/jis" type="presentation">
        <sections>
          <clause><title>Scope</title><p>Body</p>#{blocks}</clause>
        </sections>
        <annex><title>Annex</title>#{annex}</annex>
      </jis-standard>
    XML
  end

  def render(blocks)
    model = Metanorma::Jis::Docx::Model::Root.from_xml(document(blocks))
    walker.walk(model.sections)
    doc.model.body.paragraphs.drop(2).map do |paragraph|
      [paragraph_text(paragraph), paragraph.style]
    end
  end

  def paragraph_text(paragraph)
    paragraph.runs.flat_map { |run| Array(run.text).map(&:content) }.join
  end

  {
    ul: ["<ul><li><p>item</p></li></ul>", :list_paragraph, ["・ item"]],
    ol: ["<ol><li><p>first</p></li><li>second</li></ol>",
         :list_paragraph, ["1. first", "2. second"]],
    dl: ["<dl><dt>key</dt><dd><p>value</p></dd></dl>",
         :definition, ["key: value"]],
    sourcecode: ["<sourcecode><body>code\n  indented</body></sourcecode>",
                 :sourcecode, ["code", "  indented"]],
    formula: ["<formula><stem type='AsciiMath'>x+1</stem></formula>",
              :formula, ["x+1"]],
    figure: ["<figure><image src='a.png'/></figure>",
             :figure, ["[image: a.png]"]],
  }.each do |element, (xml, style, lines)|
    it "renders #{element} in a body clause with its text and style" do
      paragraphs = render(xml)
      expected = lines.map { |line| [line, resolver.paragraph_style(style)] }
      expect(paragraphs).to eq(expected)
    end
  end

  it "separates adjacent paragraphs in a definition" do
    dd = "<p>First sentence.</p><p>Second sentence.</p>"
    expect(render("<dl><dt>key</dt><dd>#{dd}</dd></dl>"))
      .to eq([["key: First sentence. Second sentence.",
               resolver.paragraph_style(:definition)]])
  end

  it "separates list items from the surrounding definition paragraphs" do
    dd = "<p>one</p><ul><li><p>x</p></li><li><p>y</p></li></ul><p>end</p>"
    expect(render("<dl><dt>key</dt><dd>#{dd}</dd></dl>"))
      .to eq([["key: one x y end", resolver.paragraph_style(:definition)]])
  end

  it "keeps inline text together in a definition without paragraphs" do
    expect(render("<dl><dt>key</dt><dd>H<sub>2</sub>O</dd></dl>"))
      .to eq([["key: H2O", resolver.paragraph_style(:definition)]])
  end

  it "adds spaces only at block boundaries in a mixed definition" do
    dd = "H<sub>2</sub>O<ol><li><p>water</p></li><li><p>ice</p></li></ol>"
    expect(render("<dl><dt>key</dt><dd>#{dd}</dd></dl>"))
      .to eq([["key: H2O water ice", resolver.paragraph_style(:definition)]])
  end

  it "separates terms and descriptions in a nested definition list" do
    dd = "<p>one</p><dl><dt>alpha</dt><dd><p>first</p></dd>" \
         "<dt>beta</dt><dd><p>second</p></dd></dl>"
    expect(render("<dl><dt>key</dt><dd>#{dd}</dd></dl>"))
      .to eq([["key: one alpha first beta second",
               resolver.paragraph_style(:definition)]])
  end

  it "separates table cells across rows in a definition" do
    dd = "<p>two</p><table><tbody><tr><td>c1</td><td>c2</td></tr>" \
         "<tr><td>c3</td></tr></tbody></table>"
    expect(render("<dl><dt>key2</dt><dd>#{dd}</dd></dl>"))
      .to eq([["key2: two c1 c2 c3", resolver.paragraph_style(:definition)]])
  end

  it "separates paragraphs and nested lists within a definition list item" do
    dd = "<ul><li><p>p1</p><p>p2</p><ul><li><p>q1</p></li></ul></li></ul>"
    expect(render("<dl><dt>key3</dt><dd>#{dd}</dd></dl>"))
      .to eq([["key3: p1 p2 q1", resolver.paragraph_style(:definition)]])
  end

  it "separates paragraphs inside notes and examples in a definition" do
    dd = "<note><p>n1</p><p>n2</p></note>" \
         "<example><p>e1</p><p>e2</p></example>"
    expect(render("<dl><dt>key4</dt><dd>#{dd}</dd></dl>"))
      .to eq([["key4: n1 n2 e1 e2", resolver.paragraph_style(:definition)]])
  end

  {
    "name" => "<name>Listing</name>a\nb",
    "fmt-name" => "<fmt-name>T</fmt-name>a\nb",
    "callout" => "a<callout target='c1'>1</callout>\nb",
  }.each do |child, content|
    it "keeps direct source lines separate around a #{child}" do
      style = resolver.paragraph_style(:sourcecode)
      expect(render("<sourcecode id='s1'>#{content}</sourcecode>"))
        .to eq([["a", style], ["b", style]])
    end
  end

  def processor_blocks(label)
    <<~XML
      <ul><li><p>#{label} list</p></li></ul>
      <dl><dt>key</dt><dd><p>value</p></dd></dl>
      <sourcecode>#{label} code</sourcecode>
      <sourcecode><fmt-name>Listing</fmt-name>#{label} line 1
      #{label} line 2</sourcecode>
      <formula><stem>x</stem><fmt-stem><semx>#{label} x</semx></fmt-stem></formula>
      <figure><image src="#{label}.png"/></figure>
    XML
  end

  def convert
    xml = document(processor_blocks("body"), processor_blocks("annex"))
    Dir.mktmpdir do |dir|
      output = File.join(dir, "blocks.docx")
      Metanorma::Jis::Processor.new.output(
        xml, "in.presentation.xml", output, :docx
      )
      DocxStructure.new(output)
    end
  end

  def expect_blocks(output, label)
    styles = output.paragraph_styles(
      /\A・ #{label} list\z/, /\Akey: value\z/,
      /\A#{label} code\z/, /\A#{label} x\z/, /\A\[image: #{label}\.png\]\z/
    )
    expect(styles.values).to eq(%w[細別符号１ 定義リスト 固定幅フォント段落 数式 図本体].zip)
    listing = output.paragraph_styles(/\A#{label} line 1\z/,
                                      /\A#{label} line 2\z/)
    expect(listing.values).to eq([["固定幅フォント段落"], ["固定幅フォント段落"]])
  end

  it "writes styled blocks in both the body and annex through the processor" do
    output = convert
    expect(output.style_names).to include("序文", "段落", "附属書見出し")
    %w[body annex].each { |label| expect_blocks(output, label) }
  end
end
