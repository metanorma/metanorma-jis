require "spec_helper"
require "pdfrb"
require "tmpdir"
require "zip"

RSpec.describe Metanorma::Jis::Processor do
  let(:language) { "ja" }
  let(:xml) { Asciidoctor.convert(source, *OPTIONS) }
  let(:presentation) do
    IsoDoc::Jis::PresentationXMLConvert.new(presxml_options)
      .convert("test", xml, true)
  end
  let(:html) do
    described_class.new.output(presentation, "test.presentation.xml",
                               "test.html", :html, language: language)
    Moxml.new.parse_html(File.read("test.html"))
  end
  let(:body) do
    described_class.new.output(presentation, "test.presentation.xml",
                               "test.docx", :docx, language: language)
    xml = Zip::File.open("test.docx") { |zip| zip.read("word/document.xml") }
    Moxml.new.parse(xml).remove_namespaces!.at_xpath("//body")
  end

  def source
    <<~ADOC
      = 寸法試験
      :title-main-ja: 寸法試験
      :title-main-en: Dimension test
      :language: #{language}
      :docnumber: 1000
      :nodoc:
      :novalid:
      :no-isobib:

      == 適用範囲

      寸法を示す。

      NOTE: 公差を除く。

      == 寸法

      .外径
      [units=mm]
      |===
      |長さ |幅

      |25 |10
      |===

      #{figure_source}
    ADOC
  end

  def figure_source
    <<~ADOC
      .試験片
      [units=mm]
      image::sample.svg[]
    ADOC
  end

  around do |example|
    Dir.mktmpdir do |dir|
      File.write(File.join(dir, "sample.svg"), <<~SVG)
        <svg xmlns="http://www.w3.org/2000/svg" width="160" height="60">
          <rect x="5" y="5" width="150" height="50" stroke="black" fill="none"/>
        </svg>
      SVG
      Dir.chdir(dir) { example.run }
    end
  end

  def units(document, path)
    document.xpath("#{path}/note[@type='units']/p").map(&:text)
  end

  def pdf_input
    mock_pdf
    render_pdf
    Moxml.new.parse(File.read("test.pdf")).remove_namespaces!
  end

  def render_pdf
    described_class.new.output(presentation, "test.presentation.xml",
                               "test.pdf", :pdf, language: language)
  end

  # The SVG has no text. Keep its marked-content position in the PDF
  # reading order so a units line below the image fails the check.
  def pdf_pages
    collector = Class.new(Pdfrb::Task::ExtractText::TextCollector) do
      def begin_marked_content(tag, _properties = nil)
        text << "[Figure]" if tag == :Figure
      end
    end
    document = Pdfrb::Document.open("test.pdf")
    document.pages.map do |page|
      reader = collector.new(document, page)
      reader.process(page.decoded_content).text.gsub(/[[:space:]]/, "")
    end
  end

  it "attaches units to both semantic blocks", :aggregate_failures do
    semantic = Moxml.new.parse(xml).remove_namespaces!
    expect(units(semantic, "//table")).to eq(["mm"])
    expect(units(semantic, "//figure")).to eq(["mm"])
  end

  it "spans both columns and retains the figure units", :aggregate_failures do
    document = Moxml.new.parse(presentation).remove_namespaces!
    row = "//table/thead/tr[1]/td[@colspan='2']"
    expect(units(document, row)).to eq(["mm"])
    expect(units(document, "//figure")).to eq(["mm"])
  end

  it "prints a units row above the HTML column headings" do
    cell = html.at_xpath("//table/thead/tr[1]/td[@colspan='2']")
    expect(cell.text.strip).to eq("単位　mm")
  end

  it "prints the HTML units before the figure image", :aggregate_failures do
    figure = html.at_xpath("//figure")
    expect(figure.at_xpath("./*[1]").text.strip).to eq("単位　mm")
    expect(figure.text.scan("mm").size).to eq(1)
    expect(figure.xpath(".//*[@class='note-label']")).to be_empty
  end

  it "keeps the ordinary HTML note label" do
    note = html.at_xpath("//div[@class='note-block'][contains(.,'公差')]")
    expect(note.at_xpath(".//*[@class='note-label']").text).not_to be_empty
  end

  # The cover also contains a table. Identify the grid by its column heading.
  def dimensions_table
    body.at_xpath("./tbl[.//t='長さ']")
  end

  def table_units
    dimensions_table.previous_element
  end

  def figure_units
    dimensions_table.next_element
  end

  it "prints units above the DOCX table", :aggregate_failures do
    row = table_units
    expect(row.xpath(".//t").map(&:text).join).to eq("単位　mm")
    expect(row.at_xpath("pPr/jc")["val"]).to eq("right")
    expect(row.at_xpath("pPr/pStyle")["val"]).to eq("afe")
    expect(dimensions_table.xpath("./tr").size).to eq(2)
  end

  it "prints units before the DOCX figure", :aggregate_failures do
    row = figure_units
    expect(row.xpath(".//t").map(&:text).join).to eq("単位　mm")
    expect(row.at_xpath("pPr/jc")["val"]).to eq("right")
    expect(row.at_xpath("pPr/pStyle")["val"]).to eq("afe")
    expect(row.at_xpath("following-sibling::*[1]").text).to include("試験片")
  end

  it "labels both units in the XML sent to the PDF stylesheet",
     :aggregate_failures do
    document = pdf_input
    row = "//table/thead/tr[1]/td[@colspan='2']"
    expect(units(document, row)).to eq(["単位　mm"])
    expect(units(document, "//figure")).to eq(["単位　mm"])
  end

  it "prints units before the table headings and image in the rendered PDF",
     :aggregate_failures do
    render_pdf
    pages = pdf_pages
    expect(pages.join.scan("単位mm").size).to eq(2)
    expect(pages).to include(a_string_including("単位mm長さ幅2510単位mm[Figure]"))
  end

  context "with English document metadata" do
    let(:language) { "en" }

    it "labels the HTML table and figure in English" do
      units = html.xpath("//*[@class='UnitStatement']").map(&:text)
      expect(units).to eq(["Units mm", "Units mm"])
    end

    it "labels the DOCX table and figure in English" do
      rows = body.xpath("./p[pPr/pStyle[@val='afe']]")
      expect(rows.map(&:text)).to eq(["Units mm", "Units mm"])
    end

    it "places the English units immediately above the dimensions table" do
      expect(table_units.text).to eq("Units mm")
    end

    it "places English figure units right after the dimensions table" do
      expect(figure_units.text).to eq("Units mm")
    end

    it "labels the PDF table and figure in English" do
      rows = pdf_input.xpath("//note[@type='units']/p")
      expect(rows.map(&:text)).to eq(["Units mm", "Units mm"])
    end
  end

  context "with subfigures" do
    def figure_source
      <<~ADOC
        .分図
        ====
        .分図a
        image::sample.svg[]

        .分図b
        image::sample.svg[]
        ====
      ADOC
    end

    it "renders both HTML subfigures" do
      captions = html.xpath("//figure/figure/figcaption").map(&:text)
      expect(captions).to match([/分図a/, /分図b/])
    end
  end
end
