# frozen_string_literal: true

require "spec_helper"
require "rexml/document"
require "tmpdir"
require "uniword"
require "zip"

# rubocop:disable-next RSpec/SpecFilePathFormat
RSpec.describe Metanorma::Jis::Docx::Renderers::CommentaryRenderer do
  def render(xml)
    Dir.mktmpdir do |dir|
      output = File.join(dir, "commentary.docx")
      Metanorma::Jis::Docx::Adapter.new.convert(xml, output)
      yield output if block_given?
      Uniword::DocumentFactory.from_file(output)
    end
  end

  def style_names(document)
    document.styles_configuration.styles.to_h do |style|
      [style.styleId, style.name&.val]
    end
  end

  def paragraphs(document)
    styles = style_names(document)
    document.body.paragraphs.map do |para|
      [para.text, styles[para.style&.value]]
    end
  end

  def number_runs(document, paragraph_style)
    styles = style_names(document)
    number = document.body.paragraphs.find do |para|
      styles[para.style&.value] == paragraph_style
    end
    number.runs.map { |run| [run.text_string, run_style(run, styles)] }
  end

  def run_style(run, styles)
    id = run.properties&.style&.value
    styles.fetch(id) if id
  end

  def source
    <<~XML
      <jis-standard xmlns="https://www.metanorma.org/ns/jis" type="presentation">
        <bibdata>
          <title language="ja">試験規格</title>
          <docidentifier type="JIS">X 0002:2026</docidentifier>
        </bibdata>
        <annex commentary="true">
          <title>解説</title>
          <p>解説本文</p>
          <clause><title>制定の趣旨</title><p>目的</p>
            <clause><title>経緯</title></clause>
          </clause>
        </annex>
        <annex><title>通常の附属書</title></annex>
      </jis-standard>
    XML
  end

  def expected_commentary(title = "試験規格", idt_number = "")
    [
      ["JIS X 0002：2026", "解説＿規格番号"], [idt_number, "解説＿IDT番号"],
      [title, "解説＿規格名称"], ["解　説", "解説＿規格名称"],
      ["解説本文", "段落"], ["制定の趣旨", "箇条１"], ["目的", "段落"], ["経緯", "箇条２"]
    ]
  end

  it "starts a separate 解説 section after the ordinary annex",
     :aggregate_failures do
    document = render(source)
    before = [["通常の附属書", "附属書見出し"], ["", nil]]
    expect(paragraphs(document).last(10)).to eq(before + expected_commentary)
    expect(break_count(document)).to eq(5)
    expect(document.body.section_properties.page_numbering.start).to eq(1)
  end

  def break_count(document)
    document.body.paragraphs.count { |p| p.properties&.section_properties }
  end

  def fields
    <<~XML
      <p class="CommentaryStandardNumber">JIS X 0002：2026</p>
      <p class="CommentaryStandardName">表示名称</p>
    XML
  end

  def adopted_source(degree, bibitem = "")
    adoption = <<~XML
      <relation type="adoptedFrom">
        <description>#{degree}</description>#{bibitem}
      </relation>
    XML
    source.sub("</bibdata>", "#{adoption}</bibdata>")
  end

  def iso_standard
    <<~XML
      <bibitem>
        <docidentifier type="ISO">ISO 60707:2001</docidentifier>
      </bibitem>
    XML
  end

  it "prints the identical international standard number in 解説＿IDT番号" do
    document = render(adopted_source("identical", iso_standard))
    expect(paragraphs(document).last(8))
      .to eq(expected_commentary("試験規格", "（ISO 60707：2001）"))
  end

  it "styles only the colon and year inside the IDT parentheses" do
    document = render(adopted_source("identical", iso_standard))
    expect(number_runs(document, "解説＿IDT番号"))
      .to eq([["（ISO 60707", nil], ["：2001", "解説＿発効年"], ["）", nil]])
  end

  it "leaves 解説＿IDT番号 blank for a modified adoption" do
    document = render(adopted_source("modified", iso_standard))
    expect(paragraphs(document).last(8)).to eq(expected_commentary)
  end

  it "uses the presentation title paragraphs once when supplied" do
    xml = adopted_source("identical").sub("<title>解説", "#{fields}<title>解説")
    document = render(xml)
    expect(paragraphs(document).last(8))
      .to eq(expected_commentary("表示名称"))
  end

  def amendment_source
    path = File.expand_path("../../../fixtures/jis_amendment.xml", __dir__)
    extra = <<~XML
      <annex commentary="true"><p>Annex text</p></annex>
      <commentary><clause><title>Purpose</title></clause></commentary>
    XML
    File.read(path).sub("</jis-standard>", "#{extra}</jis-standard>")
  end

  def commentary_adoc(path)
    <<~ADOC
      = 試験規格
      Author
      :docfile: #{path}.adoc
      :nodoc:
      :novalid:
      :no-isobib:
      :language: ja
      :docnumber: 1234
      :partnumber: 1
      :copyright-year: 2026

      == 適用範囲

      本文。

      [appendix]
      == 附属書の例

      === 附属箇条

      附属書の本文。

      [appendix%commentary]
      == 解説

      解説の前文。

      === 制定の趣旨

      趣旨本文。

      ==== 経緯

      経緯本文。

      === 改正点

      改正本文。
    ADOC
  end

  def saved_headings(path)
    xml = Zip::File.open(path) { |zip| zip.read("word/document.xml") }
    body = REXML::Document.new(xml).root.elements["w:body"]
    body.get_elements("w:p[w:r/w:tab]").map do |para|
      para.get_elements("w:r/w:t | w:r/w:tab").map do |element|
        element.name == "tab" ? "\t" : element.text
      end.join
    end
  end

  context "with commentary converted from AsciiDoc" do
    attr_reader :lines, :headings, :standard_number_runs

    # Share the saved DOCX snapshot across the pipeline assertions.
    # rubocop:disable-next RSpec/BeforeAfterAll
    before(:context) do
      Dir.mktmpdir do |dir|
        path = File.join(dir, "commentary")
        semantic = Asciidoctor.convert(commentary_adoc(path), *OPTIONS)
        xml = IsoDoc::Jis::PresentationXMLConvert.new(presxml_options)
          .convert(path, semantic, true)
        document = render(xml) { |output| @headings = saved_headings(output) }
        @lines = paragraphs(document)
        @standard_number_runs = number_runs(document, "解説＿規格番号")
      end
    end

    it "prints the part and year with the JDT full-width separator" do
      expect(lines.select { |_, style| style == "解説＿規格番号" })
        .to eq([["JIS 1234-1：2026", "解説＿規格番号"]])
    end

    it "styles the effective year separately from the JIS number and part" do
      expect(standard_number_runs)
        .to eq([["JIS 1234-1", nil], ["：2026", "解説＿発効年"]])
    end

    it "separates body, annex and commentary clause numbers with Word tabs" do
      expect(headings).to include("1\t適用範囲", "A.1\t附属箇条", "1\t制定の趣旨",
                                  "1.1\t経緯", "2\t改正点")
    end

    it "styles the displayed commentary headings at each clause depth" do
      commentary = lines.drop_while { |text, _| text != "解説の前文。" }
      expect(commentary.select { |_, style| style&.start_with?("箇条") })
        .to match([[/制定の趣旨\z/, "箇条１"], [/経緯\z/, "箇条２"], [/改正点\z/, "箇条１"]])
    end
  end

  it "omits both forms of commentary and their section for amendments",
     :aggregate_failures do
    document = render(amendment_source)
    expect(paragraphs(document).map(&:first))
      .not_to include("解　説", "Annex text", "Purpose")
    expect(break_count(document)).to eq(4)
  end
end
