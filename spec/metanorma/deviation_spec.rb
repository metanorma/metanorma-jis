require "spec_helper"
require "leptris/xml/relaxng"
require "tmpdir"

RSpec.describe Metanorma::Jis do # rubocop:disable RSpec/SpecFilePathFormat
  let(:input) do
    <<~INPUT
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

      A [deviation]*bold text* here.

      A [deviation]_italic text_ here.

      x[deviation]^2^ here.

      H[deviation]~2~O here.

      A [deviation]"`quoted`" here.

      == Requirements

      [deviation=changed]
      Revised paragraph.

      [deviation=added]
      |===
      |New cell
      |===
    INPUT
  end
  let(:output) { Asciidoctor.convert(input, *OPTIONS) }
  let(:xml) { Nokogiri::XML(output) }
  let(:deviation) { "xmlns:underline[@style='dotted'][@type='deviation']" }

  around do |example|
    Dir.mktmpdir { |dir| Dir.chdir(dir) { example.run } }
  end

  it "marks deviations in plain and formatted text", :aggregate_failures do
    expect(xml.at("//xmlns:p/#{deviation}")&.text).to eq("revised text")
    expect(xml.at("//xmlns:strong/#{deviation}")&.text).to eq("revised")
    expect(xml.at("//xmlns:em/#{deviation}")&.text).to eq("emphasized")
    expect(xml.at("//xmlns:sub/#{deviation}")&.text).to eq("i")
    expect(xml.at("//xmlns:sup/#{deviation}")&.text).to eq("2")
  end

  it "preserves bold text marked as a deviation" do
    expect(xml.at("//#{deviation}/xmlns:strong")&.text).to eq("bold text")
  end

  it "preserves italic text marked as a deviation" do
    expect(xml.at("//#{deviation}/xmlns:em")&.text).to eq("italic text")
  end

  it "preserves a superscript marked as a deviation" do
    expect(xml.at("//#{deviation}/xmlns:sup")&.text).to eq("2")
  end

  it "preserves a subscript marked as a deviation" do
    expect(xml.at("//#{deviation}/xmlns:sub")&.text).to eq("2")
  end

  it "preserves double quotation marks inside a deviation" do
    expect(xml.xpath("//#{deviation}").map(&:text)).to include("“quoted”")
  end

  it "keeps ordinary underlines unmarked" do
    expect(xml.at("//xmlns:underline[not(@style or @type)]")&.text)
      .to eq("ordinary underline")
  end

  it "marks changed paragraphs and added tables", :aggregate_failures do
    expect(xml.at("//xmlns:p[@deviation='changed']")&.text)
      .to eq("Revised paragraph.")
    expect(xml.at("//xmlns:table[@deviation='added']")&.text)
      .to include("New cell")
  end

  it "validates the converted document against the JIS schema" do
    path = File.expand_path("../../lib/metanorma/jis/jis.rng", __dir__)
    schema = Leptris::XML::RelaxNG.parse_file(path)
    document = Leptris::XML.parse(output, readonly: true)
    expect(schema.validate_report(document)).to be_empty
  end

  it "converts the document without schema diagnostics" do
    output
    report = JSON.parse(File.read("deviation.diagnostics.json"))
    rules = report.fetch("diagnostics").map { |entry| entry.fetch("rule_id") }
    expect(rules.grep(/^rng:/)).to be_empty
  end
end
