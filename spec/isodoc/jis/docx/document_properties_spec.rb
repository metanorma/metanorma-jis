# frozen_string_literal: true

require "spec_helper"

# rubocop:disable-next RSpec/SpecFilePathFormat
RSpec.describe IsoDoc::Jis::Docx::DocumentProperties do
  def cover_for(doctype, metadata, extension = "")
    Metanorma::Jis::Docx::Model::Cover.from_xml(<<~XML)
      <bibdata xmlns="https://www.metanorma.org/ns/jis">
        #{metadata}
        <ext><doctype>#{doctype}</doctype>#{extension}</ext>
      </bibdata>
    XML
  end

  let(:standard) do
    cover_for("japanese-industrial-standard", <<~XML)
      <title language="ja" type="intro">序</title>
      <title language="ja" type="main">試験方法</title>
      <title language="en" type="main">Test methods</title>
      <docidentifier type="JIS">JIS X 0000</docidentifier>
      <docnumber>0000</docnumber>
      <edition>2</edition>
      <status><stage language="ja">発行</stage><stage language="">60</stage></status>
      <copyright><from>2026</from></copyright>
    XML
  end

  let(:amendment) do
    xml = File.read(File.expand_path("../../../fixtures/jis_amendment.xml",
                                     __dir__))
    # Leave the amendment number only on the structured project number.
    xml.sub!("/AMD 1:2026", "")
    Metanorma::Jis::Docx::Model::Root.from_xml(xml).cover
  end

  let(:undated_update) do
    cover_for("amendment", <<~XML)
      <docidentifier type="JIS">X 0001:2020/AMD 1:2026</docidentifier>
      <copyright><from>2026</from></copyright>
      <relation type="updates">
        <bibitem><docidentifier type="JIS">JIS X 0001</docidentifier></bibitem>
      </relation>
    XML
  end

  let(:undated_base) do
    cover_for("amendment", <<~XML)
      <docidentifier type="JIS">X 0001/AMD 1:2031</docidentifier>
      <copyright><from>2031</from></copyright>
      <relation type="updates">
        <bibitem><docidentifier type="JIS">JIS X 0001</docidentifier></bibitem>
      </relation>
    XML
  end

  let(:corrigendum) do
    identifier = <<~XML
      <structuredidentifier>
        <project-number corrigendum="3">X 0001</project-number>
      </structuredidentifier>
    XML
    cover_for("technical-corrigendum", <<~XML, identifier)
      <docidentifier type="JIS">X 0001:2020/AMD 1:2026</docidentifier>
    XML
  end

  it "reads the main titles and publication metadata" do
    expect(standard).to have_attributes(
      title_ja: "試験方法", title_en: "Test methods", year: "2026",
      edition: "2", stage: "60", doctype: "japanese-industrial-standard"
    )
  end

  { "ja" => "第3版", "en" => "third edition" }.each do |language, label|
    it "reads the edition number alongside its #{language} label" do
      cover = cover_for("japanese-industrial-standard", <<~XML)
        <edition>3</edition><edition language="#{language}">#{label}</edition>
        <edition language="">3</edition>
      XML
      expect(cover.edition).to eq("3")
    end
  end

  def expected_properties(code, number, year, amendment = nil)
    pairs = [
      ["JIS_文書区分", "本文"],
      ["JIS_文書種別", code],
      ["JIS_規格番号", "JIS #{number}"],
      ["規格番号", "#{number}：#{year}"],
    ]
    pairs << ["JIS_追補番号", amendment] if amendment
    pairs + [
      ["JIS_NewTemplateVer", "JDT2026"],
      ["JIS_NewWordVer", "Word2019"],
      ["JIS_mode", "1"],
    ]
  end

  it "returns the JDT properties in order for a standard" do
    expect(described_class.new(standard).to_a)
      .to eq(expected_properties("1", "X 0000", "2026"))
  end

  it "omits the English language suffix from the dated standard number" do
    cover = cover_for("japanese-industrial-standard", <<~XML)
      <docidentifier type="JIS">Z 1000-1:2000(E)</docidentifier>
    XML
    expect(described_class.new(cover).to_a)
      .to eq(expected_properties("1", "Z 1000-1", "2000"))
  end

  it "uses the updated standard's year and the structured amendment number" do
    expect(described_class.new(amendment).to_a)
      .to eq(expected_properties("2", "X 0001", "2020", "1"))
  end

  it "reads an amendment supplied only in the identifier" do
    cover = cover_for("amendment", <<~XML)
      <docidentifier type="JIS">X 1000-1:2020/AMD 12:2026</docidentifier>
    XML
    expect(described_class.new(cover).to_a)
      .to eq(expected_properties("2", "X 1000-1", "2020", "12"))
  end

  it "recovers the base year from the amendment ID for an undated update" do
    expect(described_class.new(undated_update).to_a)
      .to eq(expected_properties("2", "X 0001", "2020", "1"))
  end

  it "omits the dated number when only the amendment has a year" do
    properties = described_class.new(undated_base).to_a.to_h
    expect(properties.slice("JIS_規格番号", "規格番号"))
      .to eq("JIS_規格番号" => "JIS X 0001")
  end

  it "prefers the structured corrigendum number over the AMD suffix" do
    expect(described_class.new(corrigendum).to_a)
      .to eq(expected_properties("2", "X 0001", "2020", "3"))
  end

  { "technical-report" => %w[TR 3],
    "technical-specification" => %w[TS 4] }.each do |doctype, (prefix, code)|
    it "derives the type and both numbers for a #{doctype}" do
      id = %(<docidentifier type="JIS">#{prefix} 1000:2026</docidentifier>)
      cover = cover_for(doctype, "#{id}<docnumber>1000</docnumber>")
      expect(described_class.new(cover).to_a)
        .to eq(expected_properties(code, "#{prefix} 1000", "2026"))
    end
  end
end
