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

  def body_start(body)
    breaks = body.xpath("w:p/w:pPr/w:sectPr")
    expect(breaks.xpath("w:headerReference | w:footerReference")).to be_empty
    expect(body.xpath(".//w:br[@w:type='page']")).to be_empty
    first = "(w:p[w:pPr/w:sectPr])[last()]/following-sibling::*[1]"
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
end
