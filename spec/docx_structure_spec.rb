# frozen_string_literal: true

require "spec_helper"
require_relative "support/docx_structure"

RSpec.describe DocxStructure do
  let(:sample) do
    path = File.expand_path("fixtures/golden/jis_sample.docx", __dir__)
    described_class.new(path)
  end

  let(:commentary) do
    path = File.expand_path("../reference-docs/JDT2019/ﾚｲｱｳﾄ/JDT_解説.dotx",
                            __dir__)
    described_class.new(path)
  end

  it "keeps styles on their own paragraphs and reports absent text" do
    styles = commentary.paragraph_styles(/制定の趣旨\z/, /解説作成は，/, /用語索引/)
    expect(styles).to eq(/制定の趣旨\z/ => ["aff4"], /解説作成は，/ => ["af"],
                         /用語索引/ => [])
  end

  it "selects the scope heading and paragraph without TOC or note styles" do
    styles = sample.paragraph_styles(/\A１適用範囲\z/, /\Aこの規格は，METANORMAで/)
    expect(styles.values).to eq([["afffffff5"], ["a7"]])
  end

  it "identifies nested conditional fields in both sample page headers" do
    expect(sample.header_layouts).to eq(["{PAGE}\n{IF} {IF}",
                                         "{PAGE}\n{IF} {IF}", "\n"])
  end

  def page_layout(page, property)
    root = REXML::Document.new(<<~XML).root
      <w:p xmlns:w="#{DocxStructure::NS.fetch('w')}">
        <w:r><w:t>JIS 2026 </w:t></w:r>
        <w:fldSimple w:instr="PAGE"><w:r><w:t>#{page}</w:t></w:r></w:fldSimple>
        <w:r><w:t> / </w:t></w:r>
        <w:r><w:fldChar w:fldCharType="begin"/></w:r>
        <w:r><w:instrText>DOC</w:instrText></w:r>
        <w:r><w:instrText>PROPERTY Number</w:instrText></w:r>
        <w:r><w:fldChar w:fldCharType="separate"/></w:r>
        <w:r><w:t>#{property}</w:t></w:r>
        <w:r><w:fldChar w:fldCharType="end"/></w:r>
        <w:r><w:t> 解説</w:t></w:r>
      </w:p>
    XML
    described_class::FieldLayout.new.read([root])
  end

  it "ignores refreshed results but keeps field types and literal numbers" do
    stale = page_layout(2, "Error! Unknown document property name.")
    refreshed = page_layout(17, "X 0000")
    expect([stale, refreshed]).to all(eq("JIS 2026 {PAGE} / {DOCPROPERTY} 解説"))
  end
end
