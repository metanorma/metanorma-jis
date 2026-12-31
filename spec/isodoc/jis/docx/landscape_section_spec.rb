# frozen_string_literal: true

require "spec_helper"
require "metanorma/jis"
require "tmpdir"
require "zip"

RSpec.describe "JIS DOCX landscape sections", type: :feature do
  let(:adapter) { Metanorma::Jis::Docx::Adapter.new }
  let(:source) do
    File.read(File.expand_path("../../../fixtures/jis_landscape.xml", __dir__))
  end
  let(:body) { render(source) }
  let(:portrait) { ["portrait", 11_907, 16_840] }
  let(:landscape) { ["landscape", 16_840, 11_907] }

  def template
    document_body(adapter.template_path)
  end

  def document_body(path)
    xml = Zip::File.open(path) { |zip| zip.read("word/document.xml") }
    Moxml.new.parse(xml).at_xpath("/w:document/w:body")
  end

  def render(xml, adapter: self.adapter)
    Dir.mktmpdir do |dir|
      path = File.join(dir, "landscape.docx")
      adapter.convert(xml, path)
      document_body(path)
    end
  end

  def page_sizes(body)
    body.xpath("w:p/w:pPr/w:sectPr/w:pgSz | w:sectPr/w:pgSz").map do |size|
      [size["w:orient"], size["w:w"].to_i, size["w:h"].to_i]
    end
  end

  def headers(section)
    section.xpath("w:headerReference").map do |ref|
      [ref["w:type"], ref["r:id"]]
    end
  end

  it "places the wide table between portrait pages across clauses",
     :aggregate_failures do
    boundaries = body.xpath("w:p/w:pPr/w:sectPr | w:tbl | w:sectPr | .//w:br")
    expect(boundaries.map(&:name)).to eq(%w[sectPr tbl sectPr sectPr])
    expect(body.xpath("w:p/w:r/w:t").map(&:text)).to eq(%w[Before After])
    expect(body.xpath("w:tbl/w:tr[1]/w:tc").size).to eq(8)
    expect(page_sizes(body)).to eq([portrait, landscape, portrait])
  end

  it "keeps all template headers and continuous numbering in every section",
     :aggregate_failures do
    expected = headers(template.at_xpath("w:sectPr"))
    expect(expected.size).to eq(3)
    expect(body.xpath(".//w:sectPr").map { |section| headers(section) })
      .to eq([expected] * 3)
    expect(body.xpath(".//w:pgNumType")).to be_empty
  end

  context "when the document ends in landscape" do
    let(:source) do
      <<~XML
        <jis-standard xmlns="https://www.metanorma.org/ns/jis">
          <sections><clause>
            <p>Before</p>
            <pagebreak orientation="landscape"/>
            <p>Wide</p>
            <pagebreak/>
          </clause></sections>
          <annex><pagebreak orientation="landscape"/><p>Still wide</p></annex>
        </jis-standard>
      XML
    end

    it "keeps plain and repeated breaks within the final landscape section",
       :aggregate_failures do
      expect(body.xpath("w:p/w:r/w:br[@w:type='page']").size).to eq(2)
      expect(page_sizes(body)).to eq([portrait, landscape])
      expect(body.at_xpath("w:sectPr/w:pgSz")["w:orient"]).to eq("landscape")
      expect(body.xpath(".//w:pgNumType")).to be_empty
    end

    def page_attributes(section, tag)
      section.at_xpath(tag).attributes.to_h { |attr| [attr.name, attr.value] }
    end

    # Clearing the template's sample paragraphs removes their section breaks.
    def final_section_layout(document)
      section = document.at_xpath("w:sectPr")
      {
        size: page_attributes(section, "w:pgSz"),
        margins: page_attributes(section, "w:pgMar"),
        headers: headers(section),
      }
    end

    def expect_same_sections(reused, fresh)
      expect(page_sizes(reused)).to eq(page_sizes(fresh))
      expect(final_section_layout(reused)).to eq(final_section_layout(fresh))
    end

    def expect_template_section(reused)
      expect(reused.xpath(".//w:sectPr").size).to eq(1)
      expect(final_section_layout(reused)).to eq(final_section_layout(template))
    end

    it "restores the template for the next conversion", :aggregate_failures do
      render(source)
      xml = '<jis-standard xmlns="https://www.metanorma.org/ns/jis"/>'
      reused = render(xml)
      expect_same_sections(reused, render(xml, adapter: adapter.class.new))
      expect_template_section(reused)
    end
  end
end
