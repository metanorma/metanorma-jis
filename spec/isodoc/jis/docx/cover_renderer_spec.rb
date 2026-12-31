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
      [body, names, running_text(body, zip)]
    end
  end

  # Header and footer text of each section, by kind and page type.
  def running_text(body, zip)
    texts = part_texts(zip)
    body.xpath(".//w:sectPr").map do |section|
      section.xpath("w:headerReference | w:footerReference").to_h do |ref|
        [[ref.name, ref["w:type"]], texts.fetch(ref["r:id"])]
      end
    end
  end

  def part_texts(zip)
    rels = Nokogiri::XML(zip.read("word/_rels/document.xml.rels"))
    parts = rels.root.element_children
      .select { |rel| rel["Type"].end_with?("/header", "/footer") }
    parts.to_h { |rel| [rel["Id"], text_of(zip, rel["Target"])] }
  end

  def text_of(zip, target)
    Nokogiri::XML(zip.read("word/#{target}")).xpath("//w:t").map(&:text).join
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

  # The routed JDT2026 template supplies each face's own running matter, so
  # none of the body's running heads may appear on the cover.
  def check_running_text(running, variant)
    key = { "追補" => "amd" }.fetch(variant, variant.downcase)
    path = Metanorma::Jis::Docx::StyleMapping.template_path(:"cover-#{key}")
    expect(running[0...-1]).to eq(read_layout(path).last)
  end

  def body_start(body)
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
      body, names, running = render(source(doctype, degree))
      check_running_text(running, variant)
      check_layout(body, lines = styled_text(body, names), variant)
      check_titles(lines, variant, title, marker)
      expect(body_start(body)).to eq(variant == "追補" ? "追補2の序文" : "Body")
    end
  end

  it "routes a standard by its technical-report subdoctype" do
    xml = source("japanese-industrial-standard", "unknown")
      .sub("</ext>", "<subdoctype>technical-report</subdoctype></ext>")
    lines = styled_text(*render(xml).first(2))
    expect(lines).to include(["TRロゴ", "TR"], ["表紙１＿IDT番号", ""])
  end

  def cover_from_asciidoc(attributes)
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
    styled_text(*render(presentation).first(2))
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
