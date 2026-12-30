# frozen_string_literal: true

require "spec_helper"
require "metanorma/jis"
require "uniword"
require "tmpdir"
require "zip"
require "nokogiri"

RSpec.describe Metanorma::Jis::Docx::Adapter do
  let(:fixture_xml) { File.read(File.expand_path("../../../fixtures/jis_sample.xml", __dir__)) }
  let(:output_path) { File.join(Dir.mktmpdir, "jis.docx") }

  before(:all) do
    @adapter = described_class.new
    @output = File.join(Dir.mktmpdir, "jis_all.docx")
    xml = File.read(File.expand_path("../../../../fixtures/jis_sample.xml", __FILE__))
    @adapter.convert(xml, @output)
    @doc = Uniword::DocumentFactory.from_file(@output)
  end

  it "produces a valid .docx file" do
    expect(File.exist?(@output)).to be(true)
    expect(File.size(@output)).to be > 1000
  end

  it "opens via Uniword::DocumentFactory.from_file" do
    expect(@doc).to be_a(Uniword::Wordprocessingml::DocumentRoot)
  end

  it "contains the JIS template's 600+ styles" do
    expect(@doc.styles_configuration.styles.size).to be > 600
  end

  it "contains body paragraphs with cover content" do
    texts = @doc.body.paragraphs.flat_map do |p|
      p.runs.flat_map { |r| Array(r.text).map(&:content) }
    end.compact
    expect(texts.join).to include("日本工業規格")
  end

  it "has headers from the template" do
    expect(@doc.headers.size).to be > 0
  end

  it "has footers from the template" do
    expect(@doc.footers.size).to be > 0
  end

  context "with a spacer and mixed blocks in a body clause" do
    let(:xml) do
      <<~XML
        <jis-standard xmlns="https://www.metanorma.org/ns/jis" type="presentation">
          <sections><clause id="c">
            <p>Before</p>
            <ul><li><p>item</p></li></ul>
            <p class="spacer"/>
            <ol><li><p>step</p></li></ol>
            <dl><dt>A</dt><dd><p>definition</p></dd></dl>
            <figure><image src="diagram.png"/></figure>
            <formula><fmt-stem><semx>x + y</semx></fmt-stem></formula>
            <sourcecode>result = x + y</sourcecode>
            <p>After</p>
          </clause></sections>
        </jis-standard>
      XML
    end

    # Body paragraph texts in order, with each table as its cell texts.
    def saved_body
      Dir.mktmpdir do |dir|
        path = File.join(dir, "blocks.docx")
        described_class.new.convert(xml, path)
        Zip::File.open(path) do |zip|
          document = Nokogiri::XML(zip.read("word/document.xml"))
          document.xpath("//w:body/w:p | //w:body/w:tbl")
            .map { |block| block_text(block) }
        end
      end
    end

    def block_text(block)
      block.name == "p" ? block.text : block.xpath(".//w:tc").map(&:text)
    end

    it "writes all the blocks and the protected spacer in order" do
      expected = [
        "Before", "・ item", "\u00A0", "1. step", %w[A definition],
        "[image: diagram.png]", "x + y", "result = x + y", "After"
      ]
      expect(saved_body).to eq(expected)
    end
  end

  context "with a definition list in a parsed clause" do
    let(:xml) do
      <<~XML
        <jis-standard xmlns="https://www.metanorma.org/ns/jis">
          <sections><clause>
            <p>See <xref target="c1" id="x">this clause</xref><semx
              element="xref" source="x"><fmt-xref target="c1">this clause</fmt-xref></semx>.</p>
            <ol><li><p>step</p></li></ol>
            <ul><li><p>item</p></li></ul>
            <formula><stem>q</stem></formula>
            <figure><image src="diagram.png"/></figure>
            <sourcecode><body>x = 1</body></sourcecode>
            <dl><dt>R</dt><dd><p>radius</p></dd></dl>
          </clause></sections>
        </jis-standard>
      XML
    end

    let(:body) do
      described_class.new.convert(xml, output_path)
      Uniword::DocumentFactory.from_file(output_path).body
    end

    it "writes the table alongside other clause blocks", :aggregate_failures do
      cells = body.tables.first.rows.first.cells
      expect(cells.map { |c| c.paragraphs.first.text }).to eq(%w[R radius])
      expect(body.paragraphs.map(&:text))
        .to eq(["See this clause.", "1. step", "・ item", "q",
                "[image: diagram.png]", "x = 1"])
    end
  end

  context "with symbol definitions on formulas and figures" do
    let(:xml) do
      <<~XML
        <jis-standard xmlns="https://www.metanorma.org/ns/jis">
          <sections><clause>
            <formula><stem>q</stem>
              <dl><dt>q</dt><dd><p>charge</p></dd></dl>
            </formula>
            <figure><image src="axes.png"/>
              <dl><dt>x</dt><dd><p>abscissa</p></dd></dl>
              <dl><dt>y</dt><dd><p>ordinate</p></dd></dl>
            </figure>
            <figure><key><dl><dt>z</dt><dd><p>height</p></dd></dl></key></figure>
            <formula><stem>v</stem>
              <key><dl><dt>v</dt><dd><p>velocity</p></dd></dl></key>
            </formula>
            <formula><stem>m</stem><p>where m is the mass</p></formula>
            <figure>
              <p class="ListTitle">Dimensions</p>
              <p class="dl"><em>r</em>: <strong>radius</strong></p>
              <p class="dl">d: diameter: in metres</p>
            </figure>
          </clause></sections>
        </jis-standard>
      XML
    end

    let(:body) do
      described_class.new.convert(xml, output_path)
      Uniword::DocumentFactory.from_file(output_path).body
    end

    let(:expected_tables) do
      [[%w[q charge]], [%w[x abscissa]], [%w[y ordinate]], [%w[z height]],
       [%w[v velocity]], [%w[r radius], ["d", "diameter: in metres"]]]
    end

    it "keeps direct, key-wrapped and formatted lists", :aggregate_failures do
      tables = body.tables.map { |t| t.rows.map { |r| r.cells.map(&:text) } }
      expect(tables).to eq(expected_tables)
      expect(body.paragraphs.map(&:text))
        .to include("where m is the mass", "Dimensions")
    end
  end

  context "with a nested definition list" do
    let(:xml) do
      <<~XML
        <jis-standard xmlns="https://www.metanorma.org/ns/jis">
          <sections><clause>
            <dl><dt>Dimensions</dt><dd>
              <p>Before</p>
              <dl><fmt-name>Symbols</fmt-name>
                <dt><em>r</em></dt><dd><p>radius</p></dd>
                <dt>d</dt><dd><p>diameter</p></dd>
                <note><p>In metres</p></note>
              </dl>
              <p>After</p>
            </dd></dl>
          </clause></sections>
        </jis-standard>
      XML
    end

    let(:cell) do
      described_class.new.convert(xml, output_path)
      body = Uniword::DocumentFactory.from_file(output_path).body
      body.tables.first.rows.first.cells.last
    end

    it "places the table between its title and note", :aggregate_failures do
      expect(cell.paragraphs.map(&:text))
        .to eq(["Before", "Symbols", "In metres", "After"])
      expect(cell.element_order.map(&:name)).to eq(%w[tcPr p p tbl p p])
      expect(cell.tables.first.rows.map { |row| row.cells.map(&:text) })
        .to eq([%w[r radius], %w[d diameter]])
    end
  end
end
