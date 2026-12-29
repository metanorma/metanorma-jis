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

  def interleaved_list
    <<~XML
      <ol>
        <li>
          <fmt-name>1.</fmt-name>
          <p>first</p>
          <p>second</p>
          <ol><li><p>nested</p></li></ol>
          <p>after</p>
        </li>
        <li><p>next</p></li>
      </ol>
    XML
  end

  it "keeps a continuation after its nested list in document order" do
    item = resolver.paragraph_style(:list_paragraph)
    continuation = resolver.paragraph_style(:list_continue1)
    expected = [["1. first", item], ["second", continuation],
                ["1. nested", item], ["after", continuation], ["2. next", item]]
    expect(render(interleaved_list)).to eq(expected)
  end

  it "keeps direct inline text on either side of a nested list" do
    xml = "<ul><li>before<ol><li>nested</li></ol>after</li></ul>"
    expect(render(xml).map(&:first)).to eq(["・ before", "1. nested", "after"])
  end

  def processor_blocks(label)
    <<~XML
      <ul><li><p>#{label} list</p><ol><li><p>nested</p></li></ol></li></ul>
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
      /\A・ #{label} list\z/, /\A1\. nested\z/, /\Akey: value\z/,
      /\A#{label} code\z/, /\A#{label} x\z/, /\A\[image: #{label}\.png\]\z/
    )
    expect(styles.values).to eq(%w[細別符号１ 細別符号１ 定義リスト 固定幅フォント段落 数式 図本体].zip)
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
