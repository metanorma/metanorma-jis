require "spec_helper"
require "tmpdir"

RSpec.describe Metanorma::Jis do
  around do |example|
    Dir.mktmpdir { |dir| Dir.chdir(dir) { example.run } }
  end

  it "marks deviations in inline text, paragraphs and tables" do
    xml = Nokogiri::XML(Asciidoctor.convert(<<~INPUT, *OPTIONS))
      = Document title
      Author
      :docfile: deviation.adoc
      :docnumber: 1000
      :title-main-en: Document title
      :title-main-ja: 文書名
      :nodoc:
      :no-isobib:

      == Scope

      Introductory text.

      == General

      The [deviation]#revised text# and [underline]#ordinary underline#.

      *[deviation]#revised#* and _[deviation]#emphasized#_.

      x~[deviation]+i+~ and y^[deviation]+2+^.

      == Requirements

      [deviation=changed]
      Revised paragraph.

      [deviation=added]
      |===
      |New cell
      |===
    INPUT

    deviation = "xmlns:underline[@style='dotted'][@type='deviation']"
    expect(xml.at("//xmlns:p/#{deviation}")&.text).to eq("revised text")
    expect(xml.at("//xmlns:strong/#{deviation}")&.text).to eq("revised")
    expect(xml.at("//xmlns:em/#{deviation}")&.text).to eq("emphasized")
    expect(xml.at("//xmlns:sub/#{deviation}")&.text).to eq("i")
    expect(xml.at("//xmlns:sup/#{deviation}")&.text).to eq("2")
    expect(xml.at("//xmlns:underline[not(@style or @type)]")&.text)
      .to eq("ordinary underline")
    expect(xml.at("//xmlns:p[@deviation='changed']")&.text)
      .to eq("Revised paragraph.")
    expect(xml.at("//xmlns:table[@deviation='added']")&.text)
      .to include("New cell")

    report = JSON.parse(File.read("deviation.diagnostics.json"))
    rules = report.fetch("diagnostics").map { |entry| entry.fetch("rule_id") }
    expect(rules.grep(/^rng:/)).to be_empty
  end
end
