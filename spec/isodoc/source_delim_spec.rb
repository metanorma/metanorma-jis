require "spec_helper"

RSpec.describe Metanorma::Jis do
  def presentation(lang)
    Nokogiri.XML(Metanorma::Jis::Presentation::XMLConvert
      .new(presxml_options)
      .convert("test", document(lang), true))
      .remove_namespaces!
  end

  def squash(nodes)
    nodes.map do |n|
      n.xpath(".//text()").map(&:text).join.gsub(/\s+/, " ").tr([0xA0].pack("U"), " ").strip
    end.reject(&:empty?).join
  end

  def document(lang)
    <<~INPUT
      <iso-standard xmlns="http://riboseinc.com/isoxml">
        <bibdata><language>#{lang}</language><script>#{lang == "ja" ? "Jpan" : "Latn"}</script></bibdata>
        <sections>
          <terms id="_" obligation="normative"><title>Terms</title>
            <term id="T">
              <preferred>試験</preferred>
              <source status="identical"><origin bibitem="A" citeas="JIS A 1:2020" type="standard"/></source>
              <source status="modified"><origin bibitem="B" citeas="JIS B 2:2021" type="standard"/><modification>語句を修正</modification></source>
              <definition><p>定義</p></definition>
            </term>
          </terms>
          <figure id="F"><name>Figure 1</name><image src="x.png"/>
            <source><origin bibitem="A" citeas="JIS A 1:2020" type="standard"/></source>
            <source><origin bibitem="B" citeas="JIS B 2:2021" type="standard"/></source>
          </figure>
        </sections>
        <bibliography>
          <references id="_" normative="true" obligation="informative"><title>Normative references</title>
            <bibitem id="A" type="standard"><docidentifier>JIS A 1:2020</docidentifier><title>A</title></bibitem>
            <bibitem id="B" type="standard"><docidentifier>JIS B 2:2021</docidentifier><title>B</title></bibitem>
          </references>
        </bibliography>
      </iso-standard>
    INPUT
  end

  context "in Japanese" do
    let(:xml) { presentation("ja") }

    it "joins the sources of a term with the JIS reading comma" do
      expect(squash(xml.xpath("//term/fmt-termsource")))
        .to eq("（出典：JIS A 1:2020，JIS B 2:2021，を一部変更し，語句を修正）")
    end

    it "joins the sources of a figure with the JIS reading comma" do
      expect(squash(xml.xpath("//figure/fmt-source")))
        .to eq("（出典：JIS A 1:2020，JIS B 2:2021）")
    end

    it "never joins sources with the ideographic comma or the Latin semicolon" do
      text = squash(xml.xpath("//term/fmt-termsource | //figure/fmt-source"))
      expect(text).not_to include("、")
      expect(text).not_to include("; ")
    end
  end

  context "in English" do
    let(:xml) { presentation("en") }

    it "joins the sources of a term with the Latin semicolon" do
      expect(squash(xml.xpath("//term/fmt-termsource")))
        .to eq("(SOURCE: JIS A 1:2020; JIS B 2:2021, modified, 語句を修正)")
    end

    it "joins the sources of a figure with the Latin semicolon" do
      expect(squash(xml.xpath("//figure/fmt-source")))
        .to eq("(SOURCE: JIS A 1:2020; JIS B 2:2021)")
    end
  end
end
