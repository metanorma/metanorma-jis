# frozen_string_literal: true

require "spec_helper"
require "tmpdir"
require "zip"

RSpec.describe "JDT2019 DOCX index", type: :feature do
  let(:source) do
    <<~XML
      <jis-standard xmlns="https://www.metanorma.org/ns/jis" type="presentation">
        <sections><clause><title>Scope</title></clause></sections>
        #{index}
      </jis-standard>
    XML
  end

  let(:package) do
    Dir.mktmpdir do |dir|
      output = File.join(dir, "index.docx")
      Metanorma::Jis::Docx::Adapter.new.convert(source, output)
      Zip::File.open(output) do |archive|
        %w[document styles].to_h do |name|
          [name, Moxml.new.parse(archive.read("word/#{name}.xml"))]
        end
      end
    end
  end

  let(:body) { package.fetch("document").at_xpath("//w:body") }

  let(:index) do
    <<~XML
      <index>
        <kana-index>あつりょく</kana-index>
        <kana-index>おんど</kana-index>
        <latin-index>Pressure</latin-index>
        <latin-index>Temperature</latin-index>
      </index>
    XML
  end

  let(:styles) do
    package.fetch("styles").xpath("//w:style[@w:type='paragraph']").to_h do |s|
      [s["w:styleId"], s.at_xpath("w:name")["w:val"]]
    end
  end

  def index_paragraphs
    body.xpath("w:p").drop(2).filter_map do |para|
      text = para.xpath("w:r/w:t").map(&:text).join.strip
      next if text.empty?

      [text, styles.fetch(para.at_xpath("w:pPr/w:pStyle")["w:val"])]
    end
  end

  def expected_index
    [
      ["用語索引", "用語索引見出し"],
      ["用語索引（五十音順）", "用語索引見出し"],
      ["あつりょく", "索引用語（日本語）"],
      ["おんど", "索引用語（日本語）"],
      ["用語索引（アルファベット順）", "用語索引見出し"],
      ["Pressure", "索引用語（英語）"],
      ["Temperature", "索引用語（英語）"],
    ]
  end

  it "styles the title, both headings and each entry in order" do
    expect(index_paragraphs).to eq(expected_index)
  end

  it "closes the body before the index and uses the JDT index grid",
     :aggregate_failures do
    expect(body.xpath("w:p")[1].at_xpath("w:pPr/w:sectPr")).to be_truthy
    expect(body.at_xpath("w:sectPr/w:docGrid")["w:linePitch"]).to eq("261")
  end

  def column_layout
    body.xpath(".//w:sectPr").drop(1).map do |section|
      cols = section.at_xpath("w:cols")
      [section.at_xpath("w:type")&.[]("w:val"), cols["w:num"], cols["w:sep"],
       cols["w:space"]]
    end
  end

  it "puts each alphabet's entries in two ruled columns below its heading" do
    heading = [nil, nil, nil, "425"]
    entries = %w[continuous 2 1 0]
    expect(column_layout).to eq([heading, entries, heading, entries])
  end

  def presentation_index
    semantic = Asciidoctor.convert(<<~ADOC, *OPTIONS)
      #{ASCIIDOC_BLANK_HDR}
      == 適用範囲

      ((圧力,あつりょく)) ((Pressure))

      [index]
      == Index
    ADOC
    IsoDoc::Jis::PresentationXMLConvert.new(presxml_options)
      .convert("test", semantic, true)
  end

  context "with the AsciiDoc presentation index" do
    let(:source) { presentation_index }

    def styled_terms
      body.xpath("w:p").filter_map do |para|
        name = styles[para.at_xpath("w:pPr/w:pStyle")&.[]("w:val")]
        next unless name&.start_with?("索引用語", "用語索引見出し")

        [para.xpath("w:r/w:t").map(&:text).join.strip, name]
      end
    end

    it "uses the JDT title and term styles without list markers" do
      expected = expected_index.values_at(0, 1, 2, 4, 5)
      expected[2] = ["圧力,あつりょく", "索引用語（日本語）"]
      expect(styled_terms).to eq(expected)
    end

    it "links page references to the source bookmarks", :aggregate_failures do
      targets = body.xpath(".//w:bookmarkStart").map { |b| b["w:name"] }
      fields = body.xpath(".//w:fldSimple").map { |f| f["w:instr"].split }
      expect(targets.size).to eq(2)
      expect(fields.select { |f| f.first == "PAGEREF" })
        .to match_array(targets.map { |name| ["PAGEREF", name] })
    end
  end

  context "without an index" do
    let(:index) { "" }

    it "omits the index section" do
      expect(body.xpath("w:p").map(&:text)).to eq(["Scope"])
    end
  end
end
