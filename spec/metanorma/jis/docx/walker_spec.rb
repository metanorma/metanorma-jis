# frozen_string_literal: true

require "spec_helper"
require "metanorma/jis"

RSpec.describe Metanorma::Jis::Docx::Walker do
  let(:doc) { Uniword::Builder::DocumentBuilder.new }
  let(:resolver) { Metanorma::Jis::Docx::StyleResolver.new }

  def body_text(block)
    xml = <<~XML
      <jis-standard xmlns="https://www.metanorma.org/ns/jis" type="presentation">
        <sections><clause id="c"><p>Before</p>#{block}<p>After</p></clause></sections>
      </jis-standard>
    XML
    root = Metanorma::Jis::Docx::Model::Root.from_xml(xml)
    described_class.new(doc: doc, resolver: resolver).walk(root.sections)
    doc.model.body.paragraphs.map(&:text)
  end

  it "renders unordered list items in place" do
    list = '<ul id="u"><li><p>item</p></li></ul>'
    expect(body_text(list)).to eq(["Before", "・ item", "After"])
  end

  it "renders ordered list items in place" do
    list = "<ol><li><p>first</p></li><li><p>second</p></li></ol>"
    expect(body_text(list)).to eq(["Before", "1. first", "2. second", "After"])
  end

  it "keeps nested list items separate from the parent label" do
    list = "<ol><li><p>step</p><ul><li>detail</li></ul></li></ol>"
    expect(body_text(list)).to eq(["Before", "1. step", "・ detail", "After"])
  end

  it "resumes an ordered step after its nested list without renumbering" do
    list = "<ol><li><p>Open</p><ul><li><p>Check</p></li></ul>" \
           "<p>Close</p></li><li><p>Finish</p></li></ol>"
    expect(body_text(list))
      .to eq(["Before", "1. Open", "・ Check", "Close", "2. Finish", "After"])
  end

  it "keeps inline instructions between successive nested lists" do
    list = "<ul><li><fmt-name>－</fmt-name>Start<ol><li>A</li></ol>" \
           "Next<ol><li>B</li></ol>End</li></ul>"
    expect(body_text(list))
      .to eq(["Before", "－ Start", "1. A", "Next", "1. B", "End", "After"])
  end

  it "keeps a nested list out of a direct inline label" do
    list = "<ul><li>parent<ol><li>child</li></ol></li></ul>"
    expect(body_text(list)).to eq(["Before", "・ parent", "1. child", "After"])
  end

  it "does not repeat the presentation marker in the item text" do
    list = "<ul><li><fmt-name><semx>－</semx></fmt-name><p>item</p></li></ul>"
    expect(body_text(list)).to eq(["Before", "－ item", "After"])
  end

  it "keeps a list inside a definition" do
    list = "<dl><dt>A</dt><dd><p>one</p><ul><li>two</li></ul></dd></dl>"
    expect(body_text(list)).to eq(["Before", "A: one two", "After"])
  end

  it "separates the paragraphs of a definition" do
    list = "<dl><dt>A</dt><dd><p>one</p><p>two</p></dd></dl>"
    expect(body_text(list)).to eq(["Before", "A: one two", "After"])
  end

  it "keeps inline text written directly in a definition" do
    list = "<dl><dt>A</dt><dd>a <em>b</em>c</dd></dl>"
    expect(body_text(list)).to eq(["Before", "A: a bc", "After"])
  end

  it "pairs each term with its definition" do
    list = "<dl><dt>A</dt><dd><p>one</p></dd><dt>B</dt><dd><p>two</p></dd></dl>"
    expect(body_text(list)).to eq(["Before", "A: one", "B: two", "After"])
  end

  it "renders the figure caption and image reference" do
    figure = '<figure><fmt-name>Fig</fmt-name><image src="a.png"/></figure>'
    expect(body_text(figure))
      .to eq(["Before", "Fig", "[image: a.png]", "After"])
  end

  it "keeps a caption when the figure has no image" do
    figure = "<figure><name>Caption</name></figure>"
    expect(body_text(figure)).to eq(%w[Before Caption After])
  end

  it "renders the formula stem" do
    formula = "<formula><stem><asciimath>x + y</asciimath></stem></formula>"
    expect(body_text(formula)).to eq(["Before", "x + y", "After"])
  end

  it "renders each line of the sourcecode body" do
    code = "<sourcecode><body>a &lt; b\n  c</body></sourcecode>"
    expect(body_text(code)).to eq(["Before", "a < b", "  c", "After"])
  end
end
