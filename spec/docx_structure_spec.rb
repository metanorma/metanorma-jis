# frozen_string_literal: true

require "spec_helper"
require "tmpdir"
require_relative "support/docx_structure"

RSpec.describe DocxStructure do
  let(:sample) do
    path = File.expand_path("fixtures/golden/jis_sample.docx", __dir__)
    described_class.new(path)
  end

  let(:scope_styles) do
    sample.paragraph_styles(/\A１適用範囲\z/, /\Aこの規格は，METANORMAで/).values
  end

  def template(name)
    dir = File.expand_path("../reference-docs/JDT2019/ﾚｲｱｳﾄ", __dir__)
    described_class.new(File.join(dir, "JDT_#{name}.dotx"))
  end

  def rendered_scope(heading_id, body_id)
    path = File.expand_path("../data/jis/template.docx", __dir__)
    doc = Uniword::Builder::DocumentBuilder.new(Uniword.load(path))
    doc.paragraph("1 Scope") { |p| p.style = heading_id }
    doc.paragraph("This is a JIS sample document.") { |p| p.style = body_id }
    snapshot(doc).paragraph_styles(/Scope\z/, /This is a/).values
  end

  def snapshot(doc)
    Dir.mktmpdir do |dir|
      output = File.join(dir, "scope.docx")
      Uniword::DocumentWriter.new(doc.model).save(output)
      described_class.new(output)
    end
  end

  it "matches 序文 and 段落 under different IDs in the adapter template" do
    expect(rendered_scope("affffffffa", "af5")).to eq(scope_styles)
  end

  it "rejects 索引用語番号 and 目次 under the golden scope IDs" do
    expect(rendered_scope("afffffff5", "a7")).not_to eq(scope_styles)
  end

  it "resolves the cover's local IDs to its own names", :aggregate_failures do
    cover = template("表紙_JIS")
    expect(cover.style_ids).to include("IDT2", "af5")
    expect(cover.style_names.size).to eq(cover.style_ids.size)
    expect(cover.style_names).to include("表紙１＿規格名称", "表紙１＿規格番号",
                                         "表紙４＿IDT番号", "footer")
  end

  it "resolves the preface heading and text in the Z 5999 style table" do
    path = File.expand_path("fixtures/golden/jis-z-5999.docx", __dir__)
    styles = described_class.new(path).paragraph_styles(
      /\Aまえがき\z/, /\Aこの規格は，産業標準化法に基づき/
    )
    expect(styles.values).to eq([["まえがき見出し"], ["まえがき段落"]])
  end

  it "resolves both index headings in the index style table" do
    styles = template("索引").paragraph_styles(/五十音順）\z/, /アルファベット順）\z/)
    expect(styles.values).to eq([["用語索引見出し"], ["用語索引見出し"]])
  end

  it "resolves the MOD comparison heading and cell in the MOD style table" do
    styles = template("本文_MOD").paragraph_styles(/対比表\z/, /\AJIS番号\z/)
    expect(styles.values).to eq([["附属書見出し"], ["表内＿段落"]])
  end

  it "keeps styles on their own paragraphs and reports absent text" do
    styles = template("解説").paragraph_styles(/制定の趣旨\z/, /解説作成は，/, /用語索引/)
    expect(styles).to eq(/制定の趣旨\z/ => ["箇条１"], /解説作成は，/ => ["段落"],
                         /用語索引/ => [])
  end

  it "selects the scope heading and paragraph without TOC or note styles" do
    expect(scope_styles).to eq([["序文"], ["段落"]])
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
