# frozen_string_literal: true

require "spec_helper"

RSpec.describe "JIS notation normalisation" do
  def convert(attribute = nil)
    input = <<~INPUT
      = Document title
      Author
      :docfile: test.adoc
      :docnumber: 1000
      :title-main-ja: 文書名ＡＢＣ
      :nodoc:
      :no-isobib:
      #{attribute}

      == Scope

      ＡＢＣ１２３ ㎜ （株） 、 ＆ ｶﾞ

      対応の程度 (ＩＤＴ)

      stem:[ＳＴＥＭ]

      [stem]
      ++++
      ＦＯＲＭ
      ++++

      where:

      ａ:: ㎞ の値

      [source]
      ----
      ＣＯＤＥ１、
      ----

      ....
      ＰＲＥ、
      ....

      変数 `ＴＴ、`

      [pass,format=html]
      ++++
      <script>const Ａ = 1;</script>
      ++++

      [bibliography]
      == Bibliography

      * [[[ref,ＩＤ 1]]] _Ｔｉｔｌｅ_
    INPUT
    Leptris::XML.parse(Asciidoctor.convert(input, *OPTIONS))
  end

  def text(doc, path)
    doc.xpath("//xmlns:#{path}").map(&:text).join
  end

  it "normalises the notation of the text when the document asks for it" do
    doc = convert(":jis-normalize-notation:")
    expect(text(doc, "clause/xmlns:p"))
      .to include("ABC123 mm 株式会社 ， & ガ", "対応の程度（IDT）")
    expect(text(doc, "bibdata/xmlns:title")).to include("文書名ABC")
  end

  it "leaves code, mathematics and bibliographic items as written" do
    doc = convert(":jis-normalize-notation:")
    expect(text(doc, "sourcecode")).to include("ＣＯＤＥ１、")
    expect(text(doc, "pre")).to include("ＰＲＥ、")
    expect(text(doc, "tt")).to eq "ＴＴ、"
    expect(text(doc, "passthrough")).to include("const Ａ = 1;")
    expect(text(doc, "stem")).to include("ＳＴＥＭ")
    expect(text(doc, "formula")).to include("ＦＯＲＭ", "㎞ の値")
    expect(text(doc, "bibitem")).to include("ＩＤ 1", "Ｔｉｔｌｅ")
  end

  it "leaves the text unchanged without the attribute, or with false" do
    [nil, ":jis-normalize-notation: false"].each do |attribute|
      expect(text(convert(attribute), "clause/xmlns:p"))
        .to include("ＡＢＣ１２３ ㎜ （株） 、 ＆ ｶﾞ")
    end
  end
end
