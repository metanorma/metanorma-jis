# frozen_string_literal: true

require "spec_helper"
require "metanorma/jis"
require "nokogiri"
require "tmpdir"
require "zip"

# rubocop:disable-next RSpec/SpecFilePathFormat
RSpec.describe Metanorma::Jis::Docx::Adapter do
  let(:parts) do
    fixture = File.expand_path("../../../fixtures/jis_jdt2026_blocks.xml",
                               __dir__)
    Dir.mktmpdir do |dir|
      path = File.join(dir, "blocks.docx")
      described_class.new.convert(fixture, path)
      Zip::File.open(path) do |zip|
        %w[document styles].map do |part|
          Nokogiri::XML(zip.read("word/#{part}.xml"))
        end
      end
    end
  end
  let(:body) { parts.first.at_xpath("//w:body") }
  let(:styles) { parts.last }

  let(:expected_paragraphs) do
    [
      ["寸法", "くくり見出し"],
      ["記号の意味は，次のとおりとする。", "字下げなし段落"],
      ["\u00A0", "レイアウト調整用"],
    ]
  end

  let(:expected_rows) do
    [
      [["r", "定義リスト"], ["半径", "定義リスト"]],
      [["d", "定義リスト"], ["直径", "定義リスト"]],
    ]
  end

  def styled_text(paragraph)
    id = paragraph.at_xpath("w:pPr/w:pStyle/@w:val").value
    name = styles.at_xpath("//w:style[@w:styleId='#{id}']/w:name/@w:val")
    [paragraph.text, name.value]
  end

  def definition_rows
    body.xpath("w:tbl/w:tr").map do |row|
      row.xpath("w:tc").map { |cell| styled_text(cell.at_xpath("w:p")) }
    end
  end

  it "writes the JDT2026 blocks and their styles", :aggregate_failures do
    expect(body.xpath("w:p | w:tbl").map(&:name)).to eq(%w[p p p tbl])
    expect(body.xpath("w:p").map { |p| styled_text(p) })
      .to eq(expected_paragraphs)
    expect(definition_rows).to eq(expected_rows)
  end
end
