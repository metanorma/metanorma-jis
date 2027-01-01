require "spec_helper"
require "leptris/xml/relaxng"

RSpec.describe Metanorma::Jis, "cover metadata" do
  let(:input) do
    <<~ADOC
      = Document title
      Author
      :nodoc:
      :novalid:
      :no-isobib:
      :title-main-ja: 試験方法
      :docnumber: 1000
      :docseries: X
      :copyright-year: 2026
      :competent-minister: 経済産業大臣
      :drafter: 日本規格協会
      :published-date: 2026-01-15
      :gazette-date: 2026-01-20
      :publication-date: 2026-02-01
      :continuation-date: 2029-02-01
      :expiry-date: 2032-01-31
      :proposer: 日本産業標準調査会
      :classification: 産業
      :investigative-organization: 日本産業標準調査会
      :investigative-organization-chair: 山田太郎
      :investigative-committee: 標準第一部会
      :investigative-committee-chair: 田中花子
      :same-year-revision:
      :library-ics: 01.040.01

      == Scope

      Scope.

      == Requirements

      Requirements.

      == Test methods

      Test methods.
    ADOC
  end
  let(:output) { Asciidoctor.convert(input, *OPTIONS) }
  let(:bibdata) { Nokogiri::XML(output).at("//xmlns:bibdata") }

  it "writes the plain-text drafter in the cover extension" do
    expect(bibdata.xpath("./xmlns:ext/xmlns:drafter").map(&:text))
      .to eq(["日本規格協会"])
  end

  it "writes typed dates and the revised identifier" do
    dates = bibdata.xpath("./xmlns:date").map do |date|
      [date["type"], date.at("./xmlns:on").text]
    end
    expect(dates).to contain_exactly(
      %w[published 2026-01-15],
      %w[gazette 2026-01-20], %w[publication 2026-02-01],
      %w[continuation 2029-02-01], %w[expiry 2032-01-31]
    )
    expect(bibdata.at("./xmlns:docidentifier[@primary='true']").text)
      .to eq("X 1000R:2026")
  end

  it "reads the cover fields and inherited ICS from the JIS extension" do
    ext = Metanorma::Jis::Document::Root.from_xml(output).bibdata.ext
    expect(ext).to have_attributes(
      competent_minister: "経済産業大臣", drafter: "日本規格協会",
      proposer: "日本産業標準調査会", classification: "産業",
      investigative_organization_chair: "山田太郎",
      investigative_committee_chair: "田中花子",
      same_year_revision: true
    )
    expect(ext.ics.map(&:code)).to eq(["01.040.01"])
  end

  it "keeps an explicit false revision flag without adding R" do
    header = input.sub(":same-year-revision:", ":same-year-revision: false")
    data = Nokogiri::XML(Asciidoctor.convert(header, *OPTIONS)).at("//xmlns:bibdata")
    expect(data.at("./xmlns:ext/xmlns:same-year-revision").text).to eq("false")
    expect(data.at("./xmlns:docidentifier[@primary='true']").text)
      .to eq("X 1000:2026")
  end

  it "validates the converted document against the JIS schema" do
    path = File.expand_path("../../lib/metanorma/jis/jis.rng", __dir__)
    schema = Leptris::XML::RelaxNG.parse_file(path)
    expect(schema.validate_report(Leptris::XML.parse(output, readonly: true)))
      .to be_empty
  end
end
