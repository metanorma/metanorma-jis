# frozen_string_literal: true

require "spec_helper"
require "nokogiri"
require "tmpdir"
require "zip"

RSpec.describe "JDT2019 DOCX covers", type: :feature do
  def render(xml)
    Dir.mktmpdir do |dir|
      path = File.join(dir, "cover.docx")
      Metanorma::Jis::Docx::Adapter.new.convert(xml, path)
      read_layout(path)
    end
  end

  def read_layout(path)
    Zip::File.open(path) do |zip|
      styles = Nokogiri::XML(zip.read("word/styles.xml"))
      names = styles.xpath("//w:style[@w:type='paragraph']").to_h do |style|
        [style["w:styleId"], style.at_xpath("w:name")["w:val"]]
      end
      body = Nokogiri::XML(zip.read("word/document.xml")).at_xpath("//w:body")
      [body, names]
    end
  end

  def source(doctype, degree)
    <<~XML
      <jis-standard xmlns="https://www.metanorma.org/ns/jis" type="presentation">
        <bibdata>
          <title language="en" type="title-intro">Component</title>
          <title language="ja" type="main">試験方法</title>
          <title language="en" type="main">Tests &amp; methods</title>
          <docidentifier type="JIS">X 1234:2026</docidentifier>
          <relation type="adoptedFrom">
            <description>#{degree} adopted from</description>
          </relation>
          <ext>
            <doctype language="ja">日本産業規格</doctype>
            <doctype>#{doctype}</doctype>
            <structuredidentifier><project-number amendment="2"/></structuredidentifier>
          </ext>
        </bibdata>
        <sections><clause><p>Body</p></clause></sections>
      </jis-standard>
    XML
  end

  def styled_text(body, names)
    body.xpath(".//w:p[w:pPr/w:pStyle]").map do |paragraph|
      id = paragraph.at_xpath("w:pPr/w:pStyle")["w:val"]
      [names.fetch(id), paragraph.xpath("w:r/w:t").text]
    end
  end

  def page_setup(body)
    body.xpath(".//w:sectPr").map do |section|
      section.xpath("w:pgSz/@w:w | w:pgSz/@w:h | w:pgMar/@*")
        .to_h { |attr| [attr.name, attr.value] }
    end
  end

  def reference(variant)
    path = File.expand_path("../../../../reference-docs/JDT2019/ﾚｲｱｳﾄ", __dir__)
    read_layout(File.join(path, "JDT_表紙_#{variant}.dotx"))
  end

  def check_layout(body, lines, variant)
    template, ids = reference(variant)
    expect(lines.map(&:first))
      .to include(*styled_text(template, ids).map(&:first).uniq)
    expect(page_setup(body)[0...-1]).to eq(page_setup(template))
  end

  # Each of the four cover faces closes its own section. Later breaks belong
  # to the preface and body, which have running heads.
  def body_start(body)
    breaks = body.xpath("(w:p/w:pPr/w:sectPr)[position() <= 4]")
    expect(breaks.xpath("w:headerReference | w:footerReference")).to be_empty
    expect(body.xpath(".//w:br[@w:type='page']")).to be_empty
    first = "(w:p[w:pPr/w:sectPr])[4]/following-sibling::*[1]"
    body.xpath("#{first}/w:r/w:t").text
  end

  def check_titles(lines, variant, title, marker)
    expect(lines).to include(
      ["日本工業規格", title], ["表紙１＿規格名称", "試験方法"],
      ["表紙１＿規格番号", "X 1234:2026"], ["表紙１＿IDT番号", marker],
      ["表紙４＿規格名称（英語）", "Tests & methods"], ["表紙４＿IDT番号", marker]
    )
    expect(lines).to include(["TRロゴ", variant]) if %w[TR TS].include?(variant)
    expect(lines).to include(["表紙１＿追補番号", "追補2"]) if variant == "追補"
  end

  {
    "japanese-industrial-standard" => %w[JIS 日本産業規格 identical (IDT)],
    "technical-report" => %w[TR 技術報告書 modified (MOD)],
    "technical-specification" => %w[TS 標準仕様書 non-equivalent (NEQ)],
    "amendment" => %w[追補 日本産業規格 identical (IDT)],
  }.each do |doctype, (variant, title, degree, marker)|
    it "renders the #{variant} cover and closes it before the body",
       :aggregate_failures do
      body, names = render(source(doctype, degree))
      lines = styled_text(body, names)
      check_layout(body, lines, variant)
      check_titles(lines, variant, title, marker)
      expect(body_start(body)).to eq(variant == "追補" ? "追補2の序文" : "Body")
    end
  end

  it "routes a standard by its technical-report subdoctype" do
    xml = source("japanese-industrial-standard", "unknown")
      .sub("</ext>", "<subdoctype>technical-report</subdoctype></ext>")
    lines = styled_text(*render(xml))
    expect(lines).to include(["TRロゴ", "TR"], ["表紙１＿IDT番号", ""])
  end

  def layout_from_asciidoc(attributes)
    semantic = Asciidoctor.convert(<<~ADOC, *OPTIONS)
      = Document title
      Author
      :docfile: test.adoc
      :nodoc:
      :novalid:
      :no-isobib:
      :docnumber: 1234
      :copyright-year: 2026
      #{attributes}
    ADOC
    presentation = IsoDoc::Jis::PresentationXMLConvert.new(presxml_options)
      .convert("test", semantic, true)
    render(presentation)
  end

  def cover_from_asciidoc(attributes)
    styled_text(*layout_from_asciidoc(attributes))
  end

  it "prints each JIS notice once in the cover before the foreword",
     :aggregate_failures do
    body, names = layout_from_asciidoc(standard_with_foreword)
    check_notices(styled_text(body, names))
    expect(body_start(body)).to eq("まえがき")
  end

  def check_notices(lines)
    ["主 務 大 臣", "意見又は質問", "少なくとも"].each do |phrase|
      expect(lines.filter_map { |style, text| style if text.include?(phrase) })
        .to eq(["記事欄＿段落"])
    end
  end

  {
    "technical-report" => "標準報告書(TR)は，有効期限が5年です。",
    "technical-specification" => "標準仕様書(TS)は，有効期限が3年です。",
  }.each do |doctype, validity|
    it "prints only the #{doctype} validity notice", :aggregate_failures do
      lines = cover_from_asciidoc(":language: ja\n:doctype: #{doctype}")
      texts = lines.map(&:last)
      expect(texts.grep(/有効期限が/)).to contain_exactly(include(validity))
      expect(texts.grep(/なお，日本産業規格は/)).to be_empty
      expect(texts.grep(/意見又は質問/).size).to eq(1)
    end

    it "keeps only the applicable notice on English #{doctype} covers",
       :aggregate_failures do
      lines = cover_from_asciidoc(":language: en\n:doctype: #{doctype}")
      texts = lines.map(&:last)
      expect(texts.grep(/有効期限が/)).to contain_exactly(include(validity))
      check_english_contact(texts)
      expect(texts.grep(/shall be reviewed|five years/)).to be_empty
    end
  end

  def check_english_contact(texts)
    expect(texts.grep(/Any comments or questions/)).to contain_exactly(
      end_with("Please contact 1-3-1 Kasumigaseki, Chiyoda-ku, Tokyo."),
    )
  end

  it "retains the English review notice for a Japanese Industrial Standard" do
    attributes = ":language: en\n:doctype: japanese-industrial-standard"
    lines = cover_from_asciidoc(attributes)
    expect(lines.map(&:last).grep(/at least five years/).size).to eq(1)
  end

  def mixed_notices
    <<~XML
      <boilerplate>
        <copyright-statement><clause>
          <p>原案作成者 甲</p>
          <ul><li><p>箇条書き連絡先</p></li></ul>
          <clause><p>担当部署</p></clause>
          <p>原案作成者 乙</p>
        </clause></copyright-statement>
        <feedback-statement>
          <table><tbody><tr><td>表の連絡先</td></tr></tbody></table>
          <p>問い合わせ先</p>
        </feedback-statement>
      </boilerplate>
      <sections>
    XML
  end

  def mixed_notice_blocks
    xml = source("japanese-industrial-standard", "unknown")
      .sub("<sections>", mixed_notices)
    body, = render(xml)
    body.xpath("w:p | w:tbl").filter_map do |block|
      next unless block.text.match?(/原案作成者 |連絡先|担当部署|問い合わせ先|少なくとも5年/)

      [block.name, block.text]
    end
  end

  it "keeps lists and tables in order with their cover notices" do
    expect(mixed_notice_blocks).to match(
      [["p", "原案作成者 甲"], ["p", "・ 箇条書き連絡先"], ["p", "担当部署"],
       ["p", "原案作成者 乙"], ["tbl", "表の連絡先"], ["p", "問い合わせ先"],
       ["p", /少なくとも5年/]],
    )
  end

  it "keeps additional notice paragraphs ahead of the printed closing line" do
    xml = source("japanese-industrial-standard", "unknown")
      .sub("<sections>", extended_notices)
    lines = styled_text(*render(xml))
    notices = lines.filter_map { |style, text| text if style == "記事欄＿段落" }
    expect(notices.reject(&:empty?)).to match([*notice_texts, /少なくとも5年/])
  end

  def notice_texts
    (1..8).map { |index| "追加の連絡先 #{index}" }
  end

  def extended_notices
    <<~XML
      <boilerplate><feedback-statement>
        #{notice_texts.map { |text| "<p>#{text}</p>" }.join}
      </feedback-statement></boilerplate>
      <sections>
    XML
  end

  def standard_with_foreword
    <<~ADOC
      :language: ja
      :doctype: japanese-industrial-standard
      :title-main-ja: 試験方法

      [preface]
      == まえがき

      この規格は，試験方法を規定する。

      == 適用範囲

      本文
    ADOC
  end

  it "keeps subscript text in both cover titles" do
    lines = cover_from_asciidoc(":title-main-ja: H~2~Oの試験\n" \
                                ":title-main-en: Test of H~2~O")
    expect(lines).to include(["表紙１＿規格名称", "H2Oの試験"],
                             ["表紙４＿規格名称（英語）", "Test of H2O"])
  end

  it "keeps italic text at the start of the Japanese title" do
    lines = cover_from_asciidoc(":title-main-ja: _E. coli_ の試験")
    expect(lines).to include(["表紙１＿規格名称", "E. coli の試験"])
  end

  it "uses only the JIS identifier on all faces with ISBNs and a DOI" do
    lines = cover_from_asciidoc(":isbn: 978-1\n:isbn10: 1\n" \
                                ":docidentifier-additional: DOI:10.1/x")
    numbers = lines.select { |name, _| name.end_with?("＿規格番号") }
    expected = %w[表紙１ 表紙３ 表紙４].map { |face| ["#{face}＿規格番号", "1234:2026"] }
    expect(numbers).to eq(expected)
  end
end
