# frozen_string_literal: true

require "spec_helper"
require "metanorma/jis"
require "tmpdir"
require "zip"

RSpec.describe "JDT2019 body variants", type: :feature do
  let(:parts) { render(source) }
  let(:styles) { parts.fetch(:styles) }
  let(:body) { parts.fetch(:body) }
  let(:sections) { body.xpath("w:p/w:pPr/w:sectPr | w:sectPr").to_a }

  def fixture(name)
    File.read(File.expand_path("../../../fixtures/#{name}.xml", __dir__))
  end

  def render(xml)
    Dir.mktmpdir do |dir|
      path = File.join(dir, "variant.docx")
      Metanorma::Jis::Docx::Adapter.new.convert(xml, path)
      Zip::File.open(path) do |archive|
        parser = Moxml.new
        document = parser.parse(archive.read("word/document.xml"))
        {
          styles: parser.parse(archive.read("word/styles.xml")),
          body: document.at_xpath("/w:document/w:body"),
        }
      end
    end
  end

  def style(name)
    styles.at_xpath("//w:style[w:name/@w:val='#{name}']")
  end

  def paragraphs(name)
    id = style(name)["w:styleId"]
    body.xpath(".//w:p[w:pPr/w:pStyle/@w:val='#{id}']").map do |para|
      para.xpath(".//w:t").map(&:text).join
    end
  end

  def check_body_section(index)
    # The first four sections contain the cover faces. Commentary and
    # index sections follow the comparison annex in jis_modified.
    section = sections.fetch(index)
    expect(section.at_xpath("w:type[@w:val='oddPage']")).to be_truthy
    expect(section.at_xpath("w:pgNumType[@w:start='1']")).to be_truthy
    expect(section.at_xpath("w:docGrid[@w:linePitch='340']")).to be_truthy
  end

  def check_link(name)
    paragraph = style(name)
    character = style("#{name} (文字)")
    expect(character["w:type"]).to eq("character")
    check_target(character, paragraph)
    check_target(paragraph, character)
  end

  def check_target(style, target)
    expect(style.at_xpath("w:link")["w:val"]).to eq(target["w:styleId"])
  end

  context "with a modified adoption" do
    let(:source) { fixture("jis_modified") }

    it "links the MOD body and annex styles and styles the comparison table",
       :aggregate_failures do
      check_link("附属書見出し")
      check_link("段落")
      expect(paragraphs("附属書見出し")).to include("JISと対応国際規格との対比表")
      expect(paragraphs("表内＿段落")).to include("JIS番号", "X 0002:2026")
      check_body_section(4)
    end
  end

  context "with an amendment without international direction" do
    let(:source) do
      preface = <<~XML
        <preface>
          <clause type="toc"><title>目次</title></clause>
          <foreword><title>まえがき</title><p>改正の経緯</p></foreword>
        </preface>
      XML
      fixture("jis_amendment").sub("<sections>", "#{preface}<sections>")
    end

    it "starts with the foreword and skips contents", :aggregate_failures do
      expect(paragraphs("目次見出し")).to be_empty
      expect(paragraphs("まえがき見出し")).to include("まえがき")
      expect(paragraphs("まえがき段落")).to include("改正の経緯")
      expect(paragraphs("段落")).to include("X 0001:2020を，次のように改正する。")
      check_body_section(5)
    end
  end
end
