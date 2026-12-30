require "spec_helper"

RSpec.describe Metanorma::Jis::Cleanup do
  def copyright_statement(attributes)
    input = "#{ASCIIDOC_BLANK_HDR.rstrip}\n#{attributes}\n"
    xml = Nokogiri::XML(Asciidoctor.convert(input, *OPTIONS))
    xml.xpath("//xmlns:copyright-statement//xmlns:p").map(&:text)
  end

  it "takes the minister, drafter and 制定 date from the metadata" do
    output = copyright_statement(<<~ATTRS)
      :competent-minister: 国土交通大臣
      :competent-minister_2: 総務大臣
      :drafter: 一般社団法人第一協会
      :drafter-address: 東京都千代田区1-1
      :drafter-phone: 03-0000-0000
      :drafter_2: 一般社団法人第二協会
      :drafter-address_2: 大阪府大阪市2-2
      :issued-date: 2000-02-01
    ATTRS
    expect(output[0]).to start_with("主 務 大 臣:国土交通大臣，総務大臣 " \
                                    "制定:平成十二年2月1日 改正:")
    expect(output[2..5])
      .to eq(["原 案 作 成 者:一般社団法人第一協会",
              "(東京都千代田区1-1 TEL 03-0000-0000)",
              "原 案 作 成 者:一般社団法人第二協会",
              "(大阪府大阪市2-2)"])
  end

  it "keeps the default text without the metadata" do
    output = copyright_statement("")
    expect(output[0]).to start_with("主 務 大 臣:経済産業大臣 " \
                                    "制定: 改正:")
    expect(output[2..3])
      .to eq(["原 案 作 成 者:一般財団法人日本規格協会",
              "(〒108-0073 東京都港区三田 3-11-28 三田Avanti " \
              "TEL 050-1742-6017)"])
  end

  it "takes the 制定 date from the published date without an issued date" do
    output = copyright_statement(":published-date: 2000-02-01")
    expect(output[0]).to include("制定:平成十二年2月1日 改正:")
  end

  it "keeps the default address for a drafter given without one" do
    output = copyright_statement(":drafter: 一般社団法人第一協会")
    expect(output[2..3])
      .to eq(["原 案 作 成 者:一般社団法人第一協会",
              "(〒108-0073 東京都港区三田 3-11-28 三田Avanti " \
              "TEL 050-1742-6017)"])
  end
end
