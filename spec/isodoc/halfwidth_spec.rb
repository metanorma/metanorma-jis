require "spec_helper"

RSpec.describe Metanorma::Jis do # rubocop:disable RSpec/SpecFilePathFormat
  let(:converter) { Metanorma::Jis::Presentation::XMLConvert.new(presxml_options) }
  let(:mathml) do
    Nokogiri.XML(<<~XML)
      <p lang="ja" xmlns:m="http://www.w3.org/1998/Math/MathML">
        <m:math><m:mi>Ａｚ０９</m:mi></m:math>
      </p>
    XML
  end
  let(:mixed_language_output) do
    presentation("ja", <<~XML)
      <p lang="en" id="english">Ａ<span xml:lang="ja">Ｂ<span lang="en">Ｃ</span></span></p>
      <p xml:lang="en" id="xml-english">Ｄ<span lang="ja">Ｅ</span></p>
    XML
  end

  def presentation(language, content, bibliography: "")
    input = <<~XML
      <iso-standard xmlns="http://riboseinc.com/isoxml">
        <bibdata><language>#{language}</language></bibdata>
        <sections><clause id="clause"><title>Text</title>
          #{content}
        </clause></sections>
        #{bibliography}
      </iso-standard>
    XML
    Nokogiri.XML(converter.convert("test", input, true))
  end

  it "normalizes Japanese paragraph alphanumerics and preserves punctuation" do
    output = presentation("ja", '<p id="sample">ＪＩＳ　Ｘ　０２０８（Ａｚ）：，</p>')
    expect(output.at("//*[@id='sample']").text).to eq("JIS　X　0208（Az）：，")
  end

  it "preserves full-width text in an unannotated English paragraph" do
    output = presentation("en", '<p id="sample">ＪＩＳ　Ｘ　０２０８</p>')
    expect(output.at("//*[@id='sample']").text).to eq("ＪＩＳ　Ｘ　０２０８")
  end

  it "preserves the identifier width in both the citation and reference label" do
    identifier = "ＪＩＳ　Ｚ　８３０１"
    output = presentation("ja", '<p><eref bibitemid="ref1"/></p>',
                          bibliography: <<~XML)
      <bibliography>
        <references normative="true">
          <bibitem id="ref1" type="standard">
            <title format="text/plain" type="main">Reference</title>
            <docidentifier type="JIS">#{identifier}</docidentifier>
          </bibitem>
        </references>
      </bibliography>
    XML
    expect(output.at("//xmlns:fmt-xref").text).to eq(identifier)
    expect(output.at("//xmlns:biblio-tag").text).to include(identifier)
  end

  it "preserves sourcecode in Japanese presentation XML" do
    output = presentation("ja",
                          '<sourcecode id="sample">ＪＩＳ　Ｘ　０２０８</sourcecode>')
    text = output.at("//xmlns:sourcecode").text
    expect(text.scan(/ＪＩＳ　Ｘ　０２０８|JIS　X　0208/).uniq).to eq(["ＪＩＳ　Ｘ　０２０８"])
  end

  it "uses the nearest lang or xml:lang annotation" do
    paragraphs = mixed_language_output.xpath("//*[@id='english' or " \
                                             "@id='xml-english']")
    expect(paragraphs.map(&:text)).to eq(%w(ＡBＣ ＤE))
  end

  it "normalizes explicitly Japanese text in an English document" do
    output = presentation("en", '<p xml:lang="ja" id="sample">Ａｚ０９</p>')
    expect(output.at("//*[@id='sample']").text).to eq("Az09")
  end

  it "maps every full-width letter and digit, leaving attributes untouched" do
    fullwidth = "０１２３４５６７８９ＡＢＣＤＥＦＧＨＩＪＫＬＭＮＯＰＱＲＳＴＵＶＷＸＹＺａｂｃｄｅｆｇｈｉｊｋｌｍｎｏｐｑｒｓｔｕｖｗｘｙｚ"
    xml = Nokogiri.XML("<p lang='ja' id='Ａ'>#{fullwidth}</p>")
    converter.halfwidth_alphanumerics(xml)
    ascii = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz"
    expect([xml.root.text, xml.root["id"]]).to eq([ascii, "Ａ"])
  end

  %w(sourcecode code tt stem pre bibdata docidentifier).each do |element|
    it "preserves text nested inside #{element}" do
      xml = Nokogiri.XML("<root lang='ja'><#{element}>" \
                         "<span>Ａｚ０９</span></#{element}></root>")
      converter.halfwidth_alphanumerics(xml)
      expect(xml.root.text).to eq("Ａｚ０９")
    end
  end

  it "preserves namespaced MathML outside stem" do
    converter.halfwidth_alphanumerics(mathml)
    expect(mathml.at("//m:mi").text).to eq("Ａｚ０９")
  end

  it "preserves MathML after namespaces are removed" do
    mathml.remove_namespaces!
    converter.halfwidth_alphanumerics(mathml)
    expect(mathml.at("//mi").text).to eq("Ａｚ０９")
  end
end
