require "spec_helper"

RSpec.describe Metanorma::Jis::Converter do
  def ext(attributes)
    input = "#{ASCIIDOC_BLANK_HDR.rstrip}\n#{attributes}\n"
    xml = Nokogiri::XML(Asciidoctor.convert(input, *OPTIONS))
    xml.at("//xmlns:bibdata/xmlns:ext").to_xml
  end

  def expected_ext(elements)
    <<~XML
      <ext>
        <doctype>japanese-industrial-standard</doctype>
        <flavor>jis</flavor>
        <structuredidentifier>
          <project-number>0</project-number>
        </structuredidentifier>
        #{elements}
      </ext>
    XML
  end

  it "writes the JIS ext elements from document attributes" do
    output = ext(<<~ATTRS)
      :revision-type: revision
      :legal-route: article-12
      :association-standard: JEITA ED-0001, Association standard name, revised
      :proposer: First proposer
      :proposer_2: Second proposer
      :tr-ts-type: TS type-2
      :competent-minister: 経済産業大臣
      :competent-minister_2: 国土交通大臣
      :drafter: 一般財団法人日本規格協会
      :drafter-address: 東京都港区三田3-13-12
      :drafter-phone: 03-0000-0000
      :drafter_2: Second drafter & Co
      :patent-state: confirmed
      :patent-holder: First holder
      :patent-holder-address: 東京都港区三田3-13-12
      :patent-holder_2: Second holder
      :patent-holder-address_2: Second address
      :patent-state_2: unconfirmed
      :patent-holder_3: Third holder
      :part-title-10: 第10部：その他
      :part-title-1: 第1部：一般事項
      :part-title-1-en: Part 1: General
      :part-title-2-en: Part 2: Test methods
    ATTRS
    expect(output).to be_xml_equivalent_to(expected_ext(<<~XML))
      <revision-type>revision</revision-type>
      <legal-route>article-12</legal-route>
      <based-on-association-standard>
        <docidentifier type="JEITA">JEITA ED-0001</docidentifier>
        <name>Association standard name, revised</name>
      </based-on-association-standard>
      <proposer>First proposer</proposer>
      <proposer>Second proposer</proposer>
      <tr-ts-type>TS type-2</tr-ts-type>
      <competent-minister>経済産業大臣</competent-minister>
      <competent-minister>国土交通大臣</competent-minister>
      <drafter>
        <name>一般財団法人日本規格協会</name>
        <address>東京都港区三田3-13-12</address>
        <phone>03-0000-0000</phone>
      </drafter>
      <drafter>
        <name>Second drafter &amp; Co</name>
      </drafter>
      <patent state="confirmed">
        <holder-name>First holder</holder-name>
        <holder-address>東京都港区三田3-13-12</holder-address>
      </patent>
      <patent state="unconfirmed">
        <holder-name>Second holder</holder-name>
        <holder-address>Second address</holder-address>
      </patent>
      <patent state="confirmed">
        <holder-name>Third holder</holder-name>
      </patent>
      <parts>
        <part number="1">
          <title-ja>第1部：一般事項</title-ja>
          <title-en>Part 1: General</title-en>
        </part>
        <part number="2">
          <title-en>Part 2: Test methods</title-en>
        </part>
        <part number="10">
          <title-ja>第10部：その他</title-ja>
        </part>
      </parts>
    XML
  end

  it "writes a patent notice stating there is no patent" do
    expect(ext(":patent-state: none"))
      .to be_xml_equivalent_to(expected_ext(%(<patent state="none"/>)))
  end

  it "writes nothing for empty attributes" do
    output = ext(<<~ATTRS)
      :revision-type:
      :legal-route:
      :association-standard:
      :proposer:
      :tr-ts-type:
      :competent-minister:
      :drafter:
      :patent-state:
      :patent-holder:
      :part-title-1:
    ATTRS
    expect(output).to be_xml_equivalent_to(expected_ext(""))
  end

  it "writes no patent notice for a holder without a patent state" do
    output = nil
    expect do
      output = ext(<<~ATTRS)
        :patent-holder: First holder
        :patent-holder-address_2: Second address
        :patent-holder_3: Third holder
        :patent-state_3: unconfirmed
      ATTRS
    end.to output(/notice\ for\ First\ holder\ omitted.*
                   notice\ for\ Second\ address\ omitted/mx).to_stderr
    expect(output).to be_xml_equivalent_to(expected_ext(<<~XML))
      <patent state="unconfirmed">
        <holder-name>Third holder</holder-name>
      </patent>
    XML
  end

  it "writes nothing without the attributes" do
    expect(ext("")).to be_xml_equivalent_to(expected_ext(""))
  end
end
