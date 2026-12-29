# frozen_string_literal: true

require "spec_helper"
require "metanorma/jis"
require "uniword"
require "tmpdir"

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
end
