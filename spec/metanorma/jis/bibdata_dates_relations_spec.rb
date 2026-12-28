require "spec_helper"

RSpec.describe Metanorma::Jis::Converter do
  # JIS date attribute => bibdata/date type
  dates = {
    "implemented-date" => "implemented", # 発効年
    "issued-date" => "issued", # 制定年月日
    "updated-date" => "updated", # 改正年月日
    "announced-date" => "announced", # 官報掲載日
    "published-date" => "published", # 公表年月日
    "continued-date" => "continued", # 継続年月日
    "obsoleted-date" => "obsoleted", # 有効期限
    "confirmed-date" => "confirmed", # 最終確認年
  }
  relations = %w[merges splits obsoletes]

  def convert(attributes)
    input = "#{ASCIIDOC_BLANK_HDR.rstrip}\n#{attributes}\n"
    Asciidoctor.convert(input, *OPTIONS)
  end

  def bibdata(attributes, element)
    Nokogiri::XML(convert(attributes))
      .xpath("//xmlns:bibdata/xmlns:#{element}")
  end

  def jis_file(name)
    File.expand_path("../../../lib/metanorma/jis/#{name}", __dir__)
  end

  def schema_errors(xml)
    context = Moxml.new
    context.relaxng_file(jis_file("jis.rng")).validate(context.parse(xml))
  end

  dates.each do |attribute, type|
    it "writes :#{attribute}: as the #{type} date" do
      output = bibdata(":#{attribute}: 2020-04-01", "date")
      expect(output.map { |d| [d["type"], d.text.strip] })
        .to eq([[type, "2020-04-01"]])
    end
  end

  it "writes a date given as a year only" do
    output = bibdata(":implemented-date: 2020\n:confirmed-date: 2025", "date")
    expect(output.map { |d| [d["type"], d.text.strip] })
      .to contain_exactly(%w[implemented 2020], %w[confirmed 2025])
  end

  relations.each do |type|
    it "writes :#{type}: as #{type} relations" do
      output = bibdata(":#{type}: JIS X 0001;JIS X 0002", "relation")
      expect(output.map { |r| r["type"] }).to eq([type, type])
      identifiers = output.map do |r|
        r.xpath(".//*[local-name()='docidentifier']").text
      end
      expect(identifiers).to eq(["JIS X 0001", "JIS X 0002"])
    end
  end

  it "produces dates and relations that validate against jis.rng" do
    attributes = dates.keys.map { |a| ":#{a}: 2020-04-01" } +
      relations.map { |r| ":#{r}: JIS X 0001" }
    # jis.rng requires a title and, after the scope, further clauses
    body = "== Scope\n\nText\n\n== Clause\n\nText\n\n== Clause\n\nText"
    input = [":title-main-ja: 標題", *attributes, "", body].join("\n")
    expect(schema_errors(convert(input))).to be_empty
  end

  # leptris does not enforce RELAX NG <value> choices, so check the
  # relation types as declared in the grammar
  it "enumerates the relation types in the grammar" do
    grammar = Moxml.new.parse(File.read(jis_file("biblio.rng")))
    declared = grammar.xpath(
      "//r:define[@name='DocRelationType']/r:choice/r:value",
      "r" => "http://relaxng.org/ns/structure/1.0",
    )
    expect(declared.map(&:text)).to include(*relations)
  end
end
