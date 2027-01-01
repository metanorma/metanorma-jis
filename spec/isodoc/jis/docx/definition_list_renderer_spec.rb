# frozen_string_literal: true

require "spec_helper"
require "uniword"
require "metanorma/document"

RSpec.describe Metanorma::Jis::Docx::Renderers::DefinitionListRenderer do # rubocop:disable RSpec/SpecFilePathFormat
  let(:doc) { Uniword::Builder::DocumentBuilder.new }
  let(:resolver) { Metanorma::Jis::Docx::StyleResolver.new }
  let(:table) { doc.model.body.tables.first }
  let(:list) do
    Metanorma::Document::Components::Lists::DefinitionList.from_xml(<<~XML)
      <dl>
        <fmt-name><span>Symbols</span></fmt-name>
        <dt>Radius <em>r</em></dt>
        <dd><p>Half the <strong>diameter</strong></p><p>In metres</p></dd>
        <dt>Area</dt>
        <dd><p>Surface measure</p></dd>
      </dl>
    XML
  end

  before do
    described_class.new(doc: doc, resolver: resolver).render(list)
  end

  def terms
    table.rows.map { |row| row.cells.first.paragraphs.first }
  end

  def bodies
    table.rows.map { |row| row.cells.last.paragraphs }
  end

  def parse_list(xml)
    Metanorma::Document::Components::Lists::DefinitionList.from_xml(xml)
  end

  it "renders one table" do
    expect(doc.model.body.tables.size).to eq(1)
  end

  it "disables the outer and inner table borders" do
    borders = table.properties.table_borders
    sides = %i[top bottom left right inside_h inside_v]
    expect(sides.map { |side| borders.public_send(side).val }).to all(eq("nil"))
  end

  it "renders two cells per entry" do
    expect(table.rows.map { |row| row.cells.size }).to eq([2, 2])
  end

  it "pairs each term with its definition in source order" do
    definitions = bodies.map { |paragraphs| paragraphs.map(&:text) }
    expect(terms.map(&:text).zip(definitions))
      .to eq([["Radius r", ["Half the diameter", "In metres"]],
              ["Area", ["Surface measure"]]])
  end

  it "uses the term style in the first column" do
    expect(terms.map { |p| p.style.value })
      .to all(eq(resolver.lookup(:definition_term)))
  end

  it "uses the body style for every definition paragraph" do
    expect(bodies.flatten.map { |p| p.style.value })
      .to all(eq(resolver.lookup(:definition_body)))
  end

  it "renders the formatted list title" do
    expect(doc.model.body.paragraphs.map(&:text)).to eq(["Symbols"])
  end

  it "preserves emphasis in the term" do
    expect(terms.first.runs.last.properties.italic.value).to be(true)
  end

  it "applies 強調 only to the strong text in the definition" do
    runs = bodies.first.first.runs
    expect(runs.map { |run| [run.text_string, run.properties&.style&.value] })
      .to eq([["Half the ", nil], ["diameter", resolver.lookup(:emphasis)]])
  end

  it "leaves the weight of strong text to the character style" do
    expect(bodies.first.first.runs.last.properties.bold).to be_nil
  end

  context "with a definition built without XML element order" do
    let(:list) do
      lists = Metanorma::Document::Components::Lists
      paragraph = Metanorma::Document::Components::Paragraphs::ParagraphBlock
      term = lists::DtElement.new(content: ["r"])
      body = lists::DdElement.new(p: [paragraph.new(text: ["radius"])])
      lists::DefinitionList.new(dt: [term], dd: [body])
    end

    it "reads the term content and definition paragraphs" do
      expect(table.rows.first.cells.map(&:text)).to eq(%w[r radius])
    end
  end

  context "with inline content and paragraphs in the same definition" do
    let(:list) do
      Metanorma::Document::Components::Lists::DefinitionList.from_xml(<<~XML)
        <dl>
          <dt>Length</dt>
          <dd><em>Required</em><p>In metres</p><strong>Exact</strong><em>!</em></dd>
        </dl>
      XML
    end

    it "keeps inline groups and paragraphs in source order" do
      expect(bodies.first.map(&:text))
        .to eq(["Required", "In metres", "Exact!"])
    end

    it "preserves emphasis on direct inline content" do
      expect(bodies.first.first.runs.first.properties.italic.value).to be(true)
    end
  end

  context "with notes inside and after the table" do
    let(:list) do
      parse_list(<<~XML)
        <dl>
          <dt>A</dt><dd><p>d</p><note><p>a note body</p></note></dd>
          <note><p>list note</p></note>
        </dl>
      XML
    end

    it "renders the note paragraphs in the definition cell" do
      expect(bodies.first.map(&:text)).to eq(["d", "a note body"])
    end

    it "renders the list note outside the table" do
      expect(doc.model.body.paragraphs.map(&:text)).to eq(["list note"])
    end
  end

  context "with lists in definitions" do
    let(:nested) { table.rows.last.cells.last.tables.first }

    let(:list) do
      parse_list(<<~XML)
        <dl>
          <dt>A</dt><dd><p>intro</p><ul>
            <li><p>first item</p></li><li><p>second item</p></li>
          </ul></dd>
          <dt>B</dt><dd><ol><li><p>only list</p></li></ol></dd>
          <dt>C</dt><dd><dl><dt>x</dt><dd><p>nested def</p></dd></dl></dd>
        </dl>
      XML
    end

    it "keeps the introduction and unordered items in order" do
      expect(bodies.first.map(&:text))
        .to eq(["intro", "・ first item", "・ second item"])
    end

    it "renders numbered items when the list is the entire definition" do
      expect(bodies[1].map(&:text)).to eq(["1. only list"])
    end

    it "pairs nested terms and definitions in a table in the parent cell" do
      expect(nested.rows.map { |row| row.cells.map(&:text) })
        .to eq([["x", "nested def"]])
    end

    it "ends the containing Word cell with a paragraph after the table" do
      cell = table.rows.last.cells.last
      expect(cell.element_order.map(&:name).last(2)).to eq(%w[tbl p])
    end

    it "uses the same borderless layout and styles at both levels",
       :aggregate_failures do
      cells = nested.rows.first.cells
      expect(nested.properties.table_borders.inside_v.val).to eq("nil")
      expect(cells.map { |cell| cell.paragraphs.first.style.value })
        .to eq([resolver.lookup(:definition_term),
                resolver.lookup(:definition_body)])
    end
  end

  context "with symbol lists in definition blocks" do
    let(:list) do
      parse_list(<<~XML)
        <dl><dt>Area</dt><dd>
          <formula><stem>πr²</stem>
            <dl><dt>r</dt><dd><p>radius</p></dd></dl>
          </formula>
          <figure><image src="circle.png"/>
            <key><dl><dt>d</dt><dd><p>diameter</p></dd></dl></key>
          </figure>
        </dd></dl>
      XML
    end

    it "keeps both symbol tables within the definition cell" do
      tables = table.rows.first.cells.last.tables
      expect(tables.map { |t| t.rows.first.cells.map(&:text) })
        .to eq([%w[r radius], %w[d diameter]])
    end
  end

  context "with semantic sources and their presentation copies" do
    def presented_stem(symbol)
      math = "<math><mi>#{symbol}</mi></math><asciimath>#{symbol}</asciimath>"
      <<~XML.delete("\n")
        <stem id="#{symbol}">#{math}</stem>
        <fmt-stem><semx element="stem" source="#{symbol}">#{math}</semx>
        </fmt-stem>
      XML
    end

    let(:list) do
      parse_list(<<~XML)
        <dl>
          <dt>#{presented_stem('r')}</dt>
          <dd><p>radius #{presented_stem('x')} here</p></dd>
          <dt><link id="a" target="https://example.com">Site</link><semx
            element="link" source="a"><fmt-link
            target="https://example.com">Site</fmt-link></semx></dt>
          <dd><p>website</p></dd>
          <dt><stem><math><mi>y</mi></math><asciimath>y</asciimath></stem></dt>
          <dd><p>coordinate</p></dd>
        </dl>
      XML
    end

    it "renders a symbol term only once" do
      expect(terms.first.text).to eq("r")
    end

    it "renders the displayed inline symbol once between words" do
      expect(bodies.first.first.text).to eq("radius x here")
    end

    it "renders a link label only once" do
      expect(terms[1].text).to eq("Site")
    end

    it "uses one encoding for an ordered stem without a presentation copy" do
      expect(terms.last.text).to eq("y")
    end
  end

  context "with formatted list labels and indentation whitespace" do
    let(:list) do
      parse_list(<<~XML)
        <dl>
          <dt>A</dt><dd><p>steps:</p><ol>
            <li>
              <fmt-name><semx element="autonum">a</semx>)</fmt-name>
              <p>first</p>
            </li>
            <li><fmt-name>b)</fmt-name><p>second</p>
            </li>
          </ol></dd>
          <dt>B</dt><dd><p>points:</p><ul>
            <li><fmt-name>－</fmt-name><p>bullet</p>
            </li>
          </ul></dd>
        </dl>
      XML
    end

    it "places each supplied number on the first item paragraph once" do
      expect(bodies.first.map(&:text))
        .to eq(["steps:", "a) first", "b) second"])
    end

    it "uses the supplied bullet and ignores trailing whitespace" do
      expect(bodies.last.map(&:text)).to eq(["points:", "－ bullet"])
    end
  end

  context "with references in both columns" do
    let(:list) do
      parse_list(<<~XML.delete("\n"))
        <dl><dt>A <xref id="x" target="c1">here</xref>
        <semx element="xref" source="x"><fmt-xref target="c1">here</fmt-xref></semx></dt>
        <dd><p>per <eref id="e" bibitemid="r1">that document</eref>
        <semx element="eref" source="e"><fmt-xref target="r1">that document</fmt-xref></semx>
        </p></dd></dl>
      XML
    end

    it "prints each reference just once" do
      expect([terms.first.text, bodies.first.first.text])
        .to eq(["A here", "per that document"])
    end
  end

  context "with consecutive presentation blocks in a definition" do
    let(:list) do
      parse_list(<<~XML)
        <dl><dt>R</dt><dd>
          <p>radius</p>
          <formula id="f1">
            <fmt-name><span>(1)</span></fmt-name>
            <fmt-xref-label>Formula (1)</fmt-xref-label>
            <fmt-xref-label container="c1">Clause 2, Formula (1)</fmt-xref-label>
            <stem id="s">q</stem>
            <fmt-stem><semx element="stem" source="s">q</semx></fmt-stem>
          </formula>
          <example>
            <fmt-name><span>EXAMPLE</span></fmt-name>
            <fmt-xref-label>Example</fmt-xref-label>
            <p>an <em>example</em></p>
            <p>continued</p>
          </example>
          <quote><p>a quote</p><p>another line</p></quote>
        </dd></dl>
      XML
    end

    it "separates blocks and uses only the displayed labels" do
      expected = ["radius", "q (1)", "EXAMPLE an example", "continued",
                  "a quote", "another line"]
      expect(bodies.first.map(&:text)).to eq(expected)
    end

    it "keeps inline formatting in the example" do
      expect(bodies.first[2].runs.last.properties.italic.value).to be(true)
    end
  end

  context "with a table and source code in a definition" do
    let(:list) do
      parse_list(<<~XML)
        <dl><dt>A</dt><dd>
          <p>pre</p>
          <table><tbody><tr><td>cellA</td><td>cellB</td></tr></tbody></table>
          <sourcecode><body>x = 1</body></sourcecode>
        </dd></dl>
      XML
    end

    it "retains table cells in row order" do
      expect(bodies.first.map(&:text)[0, 3]).to eq(%w[pre cellA cellB])
    end

    it "renders the source code body" do
      expect(bodies.first.map(&:text)).to include("x = 1")
    end
  end

  context "with multiline source code in a definition" do
    let(:list) do
      parse_list(<<~XML)
        <dl><dt>A</dt><dd><sourcecode><body>a = 1
        if a
          b = 2
        end</body></sourcecode></dd>
        <dt>B</dt><dd><sourcecode><body/></sourcecode></dd></dl>
      XML
    end

    it "uses a separate paragraph for each line and keeps indentation" do
      expect(bodies.first.map(&:text))
        .to eq(["a = 1", "if a", "  b = 2", "end"])
    end

    it "leaves a valid cell paragraph for an empty listing" do
      expect(bodies.last.map(&:text)).to eq([""])
    end
  end

  context "with a captioned table and notes in a definition" do
    let(:list) do
      parse_list(<<~XML)
        <dl><dt>A</dt><dd>
          <table>
            <fmt-name><span>Table 1</span></fmt-name>
            <tbody><tr><td>v</td></tr></tbody>
            <note><p>tnote</p></note>
          </table>
        </dd></dl>
      XML
    end

    it "keeps the caption, cells and notes together in reading order" do
      expect(bodies.first.map(&:text)).to eq(["Table 1", "v", "tnote"])
    end
  end

  context "with semantic and presentation maths" do
    let(:list) do
      parse_list(<<~XML)
        <dl>
          <dt><stem type="AsciiMath"><asciimath>r</asciimath></stem></dt>
          <dd><p>radius <stem><asciimath>r</asciimath></stem> here</p></dd>
          <dt><fmt-stem><semx element="stem">
            <math xmlns="http://www.w3.org/1998/Math/MathML"><mi>x</mi></math>
          </semx></fmt-stem></dt>
          <dd><p>position</p></dd>
        </dl>
      XML
    end

    it "renders an AsciiMath term" do
      expect(terms.first.text).to eq("r")
    end

    it "retains a stem between words" do
      expect(bodies.first.first.text).to eq("radius r here")
    end

    it "renders the MathML symbol in a formatted stem" do
      expect(terms.last.text.strip).to eq("x")
    end
  end

  context "with nested formatting and a presentation cross-reference" do
    let(:list) do
      parse_list(<<~XML)
        <dl>
          <dt><em><strong>bold-italic</strong></em></dt>
          <dd>
            <p><em>H<sub>2</sub>O</em></p>
            <p>see <semx element="xref" source="x"><fmt-xref target="a"><span
              class="fmt-element-name">Clause</span> <semx element="autonum"
              source="a">4</semx></fmt-xref></semx>.</p>
          </dd>
        </dl>
      XML
    end

    it "renders the reference label and number in order" do
      expect(bodies.first.last.text).to eq("see Clause 4.")
    end

    it "keeps the text of the nested term" do
      expect(terms.first.text).to eq("bold-italic")
    end

    it "keeps both 強調 and italic on the term" do
      expect(terms.first.runs.first.properties).to have_attributes(
        style: have_attributes(value: resolver.lookup(:emphasis)),
        italic: have_attributes(value: true), bold: nil
      )
    end

    it "preserves the subscript inside emphasis" do
      expect(bodies.first.first.text).to eq("H2O")
    end

    it "applies subscript formatting to the middle run" do
      style = bodies.first.first.runs[1].properties
      expect(style.vertical_align.value).to eq("subscript")
    end
  end

  context "with inline content directly inside dd and no title" do
    let(:list) do
      Metanorma::Document::Components::Lists::DefinitionList.from_xml(
        "<dl><dt>Area</dt><dd><em>Surface measure</em></dd></dl>",
      )
    end

    it "renders the inline definition" do
      expect(bodies.first.first.text).to eq("Surface measure")
    end

    it "omits the title paragraph" do
      expect(doc.model.body.paragraphs).to be_empty
    end
  end
end
