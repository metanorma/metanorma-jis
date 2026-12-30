# frozen_string_literal: true

require "spec_helper"
require "metanorma/jis"
require "uniword"
require "tmpdir"

# The spec path follows the library's metanorma/ directory.
RSpec.describe Metanorma::Jis::Docx::Renderers::ParagraphRenderer do # rubocop:disable RSpec/SpecFilePathFormat
  let(:styled_content) do
    <<~XML
      <p class="custom">body<link target="https://example.com"/></p>
      <ul><li><p>item</p></li></ul>
      <p type="floating-title"><semx element="floating-title">gr<strong>ou</strong>p</semx></p>
      <p type="noindent">flush</p>
      <clause id="t"><fmt-title>1.1 Sub</fmt-title></clause>
    XML
  end

  let(:other_blocks) do
    <<~XML
      <ol><li><p>one</p><ul><li><p>two</p></li></ul><note><p>n</p></note></li></ol>
      <sourcecode><body>code</body></sourcecode>
      <formula><stem type="MathML"><math xmlns="http://www.w3.org/1998/Math/MathML"><mi>x</mi></math></stem></formula>
      <formula><stem type="LaTeX"><latexmath>y+1</latexmath></stem></formula>
      <dl><dt>a</dt><dt><em>b</em></dt><dd><p>meaning</p><ul><li><p>more</p></li></ul></dd></dl>
      <figure><image src="a.png"/></figure>
    XML
  end

  it "styles a clause's content by type and level, in document order" do
    expect(paragraph_styles(styled_content)).to eq(
      [["1 Scope", "箇条１"], ["body", "段落"], ["・ item", "段落"],
       ["group", "くくり見出し"], ["flush", "字下げなし段落"],
       ["1.1 Sub", "箇条２"]],
    )
  end

  it "writes the other blocks of a clause instead of raising" do
    expect(paragraph_styles(other_blocks).map(&:first).drop(1)).to eq(
      ["1. one", "・ two", "注記　n", "code", "x", "y+1", "a, b: meaning",
       "・ more", "[image: a.png]"],
    )
  end

  def figures
    <<~XML
      <figure><fmt-name>Plan</fmt-name><image src="drawings/plan.png"/></figure>
      <figure><fmt-name>Views</fmt-name>
        <figure><image src="front.svg"/></figure>
        <figure><image src="data:image/png;base64,AAAA" filename="side.png"/></figure>
      </figure>
    XML
  end

  it "identifies each figure and subfigure image under its caption" do
    expect(paragraph_styles(figures).drop(1)).to eq(
      [["Plan", "図題"], ["[image: drawings/plan.png]", "段落"],
       ["Views", "図題"], ["[image: front.svg]", "段落"],
       ["[image: side.png]", "段落"]],
    )
  end

  def definitions
    <<~XML
      <dl><dt><stem><asciimath>x</asciimath></stem></dt>
        <dd><p type="noindent">variable</p></dd>
        <dt>terms</dt>
        <dd><ul><li><p>first</p></li></ul><p>last</p></dd>
      </dl>
    XML
  end

  it "preserves styles and block order in consecutive definitions" do
    expect(paragraph_styles(definitions).drop(1)).to eq(
      [["x: variable", "字下げなし段落"], ["terms", "段落"],
       ["・ first", "段落"], ["last", "段落"]],
    )
  end

  def nested_annex
    <<~XML
      <annex id="a"><fmt-title>Annex A</fmt-title>
        <clause id="a1"><fmt-title>A.1 Sub</fmt-title>
          <clause id="a11"><fmt-title>A.1.1 Details</fmt-title>
            <p type="noindent">Flush</p>
          </clause>
        </clause>
      </annex>
    XML
  end

  it "increments heading levels for subclauses in annexes" do
    expect(paragraph_styles("", annex: nested_annex).drop(1)).to eq(
      [["Annex A", "くくり見出し"], ["A.1 Sub", "箇条２"],
       ["A.1.1 Details", "箇条３"], ["Flush", "字下げなし段落"]],
    )
  end

  def paragraph_styles(content, annex: "")
    xml = <<~XML
      <jis-standard xmlns="https://www.metanorma.org/ns/jis" type="presentation">
        <sections><clause id="s"><fmt-title>1 Scope</fmt-title>#{content}</clause></sections>
        #{annex}
      </jis-standard>
    XML
    Dir.mktmpdir do |dir|
      output = File.join(dir, "out.docx")
      Metanorma::Jis::Docx::Adapter.new.convert(xml, output)
      style_names_by_text(Uniword::DocumentFactory.from_file(output))
    end
  end

  # Names, not ids: an id means a different style in each JDT template.
  def style_names_by_text(docx)
    names = docx.styles_configuration.styles.to_h do |style|
      [style.styleId, style.name&.val]
    end
    docx.body.paragraphs.map { |p| [text_of(p), names[style_id_of(p)]] }
  end

  def text_of(para)
    para.runs.flat_map { |run| Array(run.text).map(&:content) }.join
  end

  def style_id_of(para)
    Array(para.properties&.style).first&.value
  end
end
