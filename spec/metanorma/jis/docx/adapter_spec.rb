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

    def saved_body
      Dir.mktmpdir do |dir|
        path = File.join(dir, "blocks.docx")
        described_class.new.convert(xml, path)
        Zip::File.open(path) do |zip|
          document = Nokogiri::XML(zip.read("word/document.xml"))
          document.xpath("//w:body/w:p").map(&:text)
        end
      end
    end

    it "writes all the blocks and the protected spacer in order" do
      expected = [
        "Before", "・ item", "\u00A0", "1. step", "A: definition",
        "[image: diagram.png]", "x + y", "result = x + y", "After"
      ]
      expect(saved_body).to eq(expected)
    end
  end
end
