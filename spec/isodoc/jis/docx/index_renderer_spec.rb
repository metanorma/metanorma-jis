# frozen_string_literal: true

require "spec_helper"
require "tmpdir"
require "uniword"

RSpec.describe "JDT2019 DOCX index", type: :feature do
  def document_for(index)
    xml = <<~XML
      <jis-standard xmlns="https://www.metanorma.org/ns/jis" type="presentation">
        <sections><clause><title>Scope</title></clause></sections>
        #{index}
      </jis-standard>
    XML
    Dir.mktmpdir do |dir|
      output = File.join(dir, "index.docx")
      Metanorma::Jis::Docx::Adapter.new.convert(xml, output)
      Uniword::DocumentFactory.from_file(output)
    end
  end

  let(:document) do
    document_for(<<~XML)
      <index>
        <kana-index>あつりょく</kana-index>
        <kana-index>おんど</kana-index>
        <latin-index>Pressure</latin-index>
        <latin-index>Temperature</latin-index>
      </index>
    XML
  end

  let(:styles) do
    document.styles_configuration.styles.select(&:paragraph_style?)
      .to_h { |style| [style.styleId, style.name.val] }
  end

  def index_paragraphs
    document.body.paragraphs.drop(2).map do |paragraph|
      [paragraph.text, styles.fetch(paragraph.style.value)]
    end
  end

  def expected_index
    [
      ["索引", "用語索引見出し"],
      ["用語索引（五十音順）", "用語索引見出し"],
      ["あつりょく", "索引用語（日本語）"],
      ["おんど", "索引用語（日本語）"],
      ["用語索引（アルファベット順）", "用語索引見出し"],
      ["Pressure", "索引用語（英語）"],
      ["Temperature", "索引用語（英語）"],
    ]
  end

  it "styles the title, both headings and each entry in order" do
    expect(index_paragraphs).to eq(expected_index)
  end

  it "closes the body before the index and uses the JDT index grid",
     :aggregate_failures do
    paragraphs = document.body.paragraphs
    breaks = paragraphs.select { |p| p.properties&.section_properties }
    expect(breaks).to eq([paragraphs.fetch(1)])
    expect(document.body.section_properties.doc_grid.line_pitch).to eq(261)
  end

  it "omits the index section when there is no index" do
    expect(document_for("").body.paragraphs.map(&:text)).to eq(["Scope"])
  end
end
