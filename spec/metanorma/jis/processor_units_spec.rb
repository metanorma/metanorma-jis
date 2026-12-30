require "spec_helper"
require "tmpdir"

RSpec.describe Metanorma::Jis::Processor do
  let(:source) do
    <<~ADOC
      = 寸法試験
      :title-main-ja: 寸法試験
      :title-main-en: Dimension test
      :language: ja
      :docnumber: 1000
      :nodoc:
      :novalid:
      :no-isobib:

      == 適用範囲

      寸法を示す。

      == 寸法

      .外径
      [units=mm]
      |===
      |長さ |幅

      |25 |10
      |===

      .試験片
      [units=mm]
      image::sample.svg[]
    ADOC
  end

  let(:xml) { Asciidoctor.convert(source, *OPTIONS) }
  let(:presentation) do
    IsoDoc::Jis::PresentationXMLConvert.new(presxml_options)
      .convert("test", xml, true)
  end
  let(:html) do
    described_class.new.output(presentation, "test.presentation.xml",
                               "test.html", :html, language: "ja")
    Moxml.new.parse_html(File.read("test.html"))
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

  it "prints the unit in each HTML block", :aggregate_failures do
    expect(html.at_xpath("//table/thead/tr[1]").text).to include("mm")
    expect(html.at_xpath("//figure").text).to include("mm")
  end
end
