# frozen_string_literal: true

require "spec_helper"
require "metanorma/jis"
require "nokogiri"

RSpec.describe Metanorma::Jis::Docx::Walker do
  let(:doc) { Uniword::Builder::DocumentBuilder.new }
  let(:resolver) { Metanorma::Jis::Docx::StyleResolver.new }

  def rendered_body(block)
    xml = <<~XML
      <jis-standard xmlns="https://www.metanorma.org/ns/jis" type="presentation">
        <sections><clause id="c"><p>Before</p>#{block}<p>After</p></clause></sections>
      </jis-standard>
    XML
    root = Metanorma::Jis::Docx::Model::Root.from_xml(xml)
    described_class.new(doc: doc, resolver: resolver).walk(root.sections)
    Nokogiri::XML(doc.model.to_xml).at_xpath("//w:body")
  end

  # Paragraph texts in order, with a table as rows of cells of paragraphs.
  def body_text(block)
    rendered_body(block).xpath("w:p | w:tbl").map do |child|
      child.name == "p" ? paragraph_text(child) : table_text(child)
    end
  end

  def table_text(table)
    table.xpath("w:tr").map do |row|
      row.xpath("w:tc").map do |cell|
        cell.xpath("w:p").map { |para| paragraph_text(para) }
      end
    end
  end

  # The model XML is indented, so read only the text of the runs.
  def paragraph_text(paragraph)
    paragraph.xpath(".//w:t").map(&:text).join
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
    expect(body_text(list))
      .to eq(["Before", [[["A"], ["one", "・ two"]]], "After"])
  end

  it "separates the paragraphs of a definition" do
    list = "<dl><dt>A</dt><dd><p>one</p><p>two</p></dd></dl>"
    expect(body_text(list)).to eq(["Before", [[["A"], %w[one two]]], "After"])
  end

  it "keeps inline text written directly in a definition" do
    list = "<dl><dt>A</dt><dd>a <em>b</em>c</dd></dl>"
    expect(body_text(list)).to eq(["Before", [[["A"], ["a bc"]]], "After"])
  end

  it "pairs each term with its definition" do
    list = "<dl><dt>A</dt><dd><p>one</p></dd><dt>B</dt><dd><p>two</p></dd></dl>"
    expect(body_text(list))
      .to eq(["Before", [[["A"], ["one"]], [["B"], ["two"]]], "After"])
  end

  context "with bookmarks in a paragraph, a list, a definition and a figure" do
    let(:blocks) do
      <<~XML
        <p><bookmark id="a"/>text</p>
        <ul><li><p><bookmark id="b"/>item</p></li></ul>
        <dl><dt>A</dt><dd><p><bookmark id="c"/>one</p>
          <figure><image src="a.png"/>
            <dl><dt>x</dt><dd><p><bookmark id="d"/>two</p></dd></dl>
          </figure></dd></dl>
      XML
    end

    it "keeps them all with unique ids", :aggregate_failures do
      starts = rendered_body(blocks).xpath(".//w:bookmarkStart")
      expect(starts.map { |mark| mark["w:name"] }).to eq(%w[a b c d])
      expect(starts.map { |mark| mark["w:id"] }.uniq.size).to eq(4)
    end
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
