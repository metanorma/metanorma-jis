# frozen_string_literal: true

require "spec_helper"
require "tmpdir"
require "zip"

RSpec.describe "JDT2019 DOCX sections", type: :feature do
  # Read the saved package once. Follow each reference through its relationship
  # so an unused template header cannot satisfy a running-head assertion.
  # rubocop:disable-next RSpec/BeforeAfterAll
  before(:context) do
    render(source)
  end

  def render(xml)
    Dir.mktmpdir do |dir|
      output = File.join(dir, "sections.docx")
      Metanorma::Jis::Docx::Adapter.new.convert(xml, output)
      Zip::File.open(output) { |package| read_package(package) }
    end
  end

  def source(ids = '<docidentifier type="JIS">Z 1234:2026</docidentifier>')
    <<~XML
      <jis-standard xmlns="https://www.metanorma.org/ns/jis" type="presentation">
        <bibdata>#{ids}</bibdata>
        <preface><foreword><title>まえがき</title></foreword></preface>
        <sections><clause><title>Scope</title></clause></sections>
        <annex><title>Annex</title></annex>
        <commentary><title>解説</title></commentary>
        <index><kana-index>あ</kana-index></index>
      </jis-standard>
    XML
  end

  def source_with_isbn
    source(<<~XML)
      <docidentifier type="JIS" primary="true">Z 1234:2026</docidentifier>
      <docidentifier type="ISBN">978-4-542-00000-0</docidentifier>
    XML
  end

  def running_headers(type)
    sections.drop(1).map do |section|
      text(part(section, :header, type)).sub(/\A\d+/, "").strip
    end
  end

  def expected_headers
    ["Z 1234:2026", "Z 1234:2026", "Z 1234:2026  解説", "Z 1234:2026  索引"]
  end

  attr_reader :sections, :body, :parts, :properties

  def read_package(package)
    xml = Moxml.new
    document = xml.parse(package.read("word/document.xml"))
    @body = document.at_xpath("/w:document/w:body")
    @sections = body.xpath("w:p/w:pPr/w:sectPr | w:sectPr").to_a
    @parts = read_parts(xml, package)
    @properties = read_properties(xml, package)
  end

  def read_properties(xml, package)
    custom = xml.parse(package.read("docProps/custom.xml"))
    custom.root.elements.to_h { |node| [node["name"], node.text] }
  end

  def read_parts(xml, package)
    rels = xml.parse(package.read("word/_rels/document.xml.rels"))
    rels.root.elements.filter_map do |rel|
      next unless rel["Type"].match?(%r{/(header|footer)\z})

      [rel["Id"], xml.parse(package.read("word/#{rel['Target']}"))]
    end.to_h
  end

  def part(section, kind, type = "default")
    ref = section.at_xpath("w:#{kind}Reference[@w:type='#{type}']")
    parts.fetch(ref["r:id"])
  end

  def text(part)
    part.xpath("//w:t").map(&:text).join
  end

  def section_order
    order = body.xpath("w:p/w:pPr/w:sectPr | w:p/w:r/w:t | w:sectPr")
    order.map { |node| node.name == "sectPr" ? "|" : node.text }
  end

  it "closes the cover, preface, body and commentary before the final index",
     :aggregate_failures do
    expect(sections.size).to eq(5)
    expect(section_order)
      .to eq(["日本工業規格", "Z 1234:2026", "|", "まえがき", "|", "Scope",
              "Annex", "|", "解説", "|", "索引", "|"])
    expect(body.xpath(".//w:br")).to be_empty
  end

  it "preserves the two A4 sizes used by the layouts" do
    sizes = sections.map do |section|
      size = section.at_xpath("w:pgSz")
      [size["w:w"], size["w:h"]]
    end
    expect(sizes).to eq(([%w[11907 16840]] * 3) + ([%w[11906 16838]] * 2))
  end

  it "keeps the cover unnumbered and starts the body on an odd page",
     :aggregate_failures do
    fields = "w:headerReference | w:footerReference | w:pgNumType"
    expect(sections.first.xpath(fields)).to be_empty
    expect(sections[2].at_xpath("w:type")["w:val"]).to eq("oddPage")
  end

  it "starts each numbered section at one" do
    numbers = sections.drop(1).map { |s| s.at_xpath("w:pgNumType") }
    formats = numbers.map { |n| [n["w:fmt"], n["w:start"]] }
    expect(formats).to eq([%w[decimal 1]] * 4)
  end

  %w[default even].each do |type|
    it "binds the document identifier and section labels on #{type} pages",
       :aggregate_failures do
      expect(running_headers(type)).to eq(expected_headers)
      expect(properties.fetch("規格番号")).to eq("Z 1234:2026")
    end
  end

  it "keeps the ISBN out of the running headers and the Word field property",
     :aggregate_failures do
    render(source_with_isbn)
    expect(running_headers("default")).to eq(expected_headers)
    expect(running_headers("even")).to eq(expected_headers)
    expect(properties.fetch("規格番号")).to eq("Z 1234:2026")
    expect(section_order.first(3)).to eq(["日本工業規格", "Z 1234:2026", "|"])
  end

  it "keeps the preface PAGE field and the back matter page formulas",
     :aggregate_failures do
    footers = sections.values_at(1, 3, 4).map { |s| part(s, :footer) }
    labels = footers.map { |footer| text(footer) }
    expect(labels).to match([/（\d+）/, /解　\d+/, /索　\d+/])
    expect(footers.map { |f| f.xpath("//w:instrText").map(&:text).join })
      .to match([/PAGE/, /PAGE.*解説P/, /PAGE.*索P/])
  end

  it "supplies both page offsets" do
    expect(properties).to include("解説P" => "1", "索P" => "1")
  end

  def presentation_source
    <<~XML
      <jis-standard xmlns="https://www.metanorma.org/ns/jis" type="presentation">
        <bibdata><docidentifier type="JIS">Z 1234:2026</docidentifier></bibdata>
        <preface>
          <clause type="participants"><title>委員構成表</title></clause>
          <foreword><title>まえがき</title></foreword>
          <clause><title>Other</title></clause>
          <introduction><title>序文</title></introduction>
          <clause><title>Last</title></clause>
        </preface>
        <sections><clause><title>Scope</title></clause></sections>
        <indexsect><fmt-title>用語索引</fmt-title><p>圧力</p></indexsect>
        <indexsect><title>Index</title><p>Pressure</p></indexsect>
      </jis-standard>
    XML
  end

  context "with standard presentation sections" do
    # rubocop:disable-next RSpec/BeforeAfterAll
    before(:context) { render(presentation_source) }

    it "keeps participants and other preface clauses in their XML order" do
      expect(section_order.drop(3).take(6))
        .to eq(%w[委員構成表 まえがき Other 序文 Last |])
    end

    it "renders all indexsect content in the JDT index layout",
       :aggregate_failures do
      expect(section_order.last(7)).to eq(%w[Scope | 用語索引 圧力 Index Pressure |])
      expect(sections.size).to eq(4)
      expect(sections.last.at_xpath("w:docGrid")["w:linePitch"]).to eq("261")
      expect(text(part(sections.last, :header))).to end_with("索引")
      expect(text(part(sections.last, :footer))).to start_with("索　")
    end
  end
end
