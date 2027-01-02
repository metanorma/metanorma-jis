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

  let(:package) { render_package(source) }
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

  def render_package(xml)
    Dir.mktmpdir do |dir|
      output = File.join(dir, "index.docx")
      Metanorma::Jis::Docx::Adapter.new.convert(xml, output)
      Zip::File.open(output) do |archive|
        %w[document styles].to_h do |name|
          [name, Moxml.new.parse(archive.read("word/#{name}.xml"))]
        end
      end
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
      ["用語索引（五十音順）", "用語索引見出し"],
      ["あつりょく", "索引用語（日本語）"],
      ["おんど", "索引用語（日本語）"],
      ["用語索引（アルファベット順）", "用語索引見出し"],
      ["Pressure", "索引用語（英語）"],
      ["Temperature", "索引用語（英語）"],
    ]
  end

  it "opens with the kana heading and styles both groups in order" do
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

  def presentation_index(terms)
    semantic = Asciidoctor.convert(<<~ADOC, *OPTIONS)
      #{ASCIIDOC_BLANK_HDR}
      == 適用範囲

      #{terms}

      [index]
      == Index
    ADOC
    IsoDoc::Jis::PresentationXMLConvert.new(presxml_options)
      .convert("test", semantic, true)
  end

  context "with the AsciiDoc presentation index" do
    let(:source) { presentation_index("((圧力,あつりょく)) ((Pressure))") }

    def styled_paragraphs
      body.xpath("w:p").filter_map do |para|
        name = styles[para.at_xpath("w:pPr/w:pStyle")&.[]("w:val")]
        next unless name&.start_with?("索引用語", "用語索引見出し")

        [para, name]
      end
    end

    def styled_terms
      styled_paragraphs.map do |para, name|
        [para.xpath("w:r/w:t").map(&:text).join.strip, name]
      end
    end

    def entry_lines
      styled_paragraphs.filter_map do |para, name|
        next unless name.start_with?("索引用語")

        para.xpath("w:r/w:t | w:r/w:tab | w:fldSimple").map do |node|
          case node.name
          when "tab" then "\t"
          when "fldSimple" then node["w:instr"].split.first
          else node.text
          end
        end.join
      end
    end

    it "uses only the alphabet headings and styled terms without markers" do
      expected = expected_index.values_at(0, 1, 3, 4)
      expected[1] = ["圧力,あつりょく", "索引用語（日本語）"]
      expect(styled_terms).to eq(expected)
    end

    it "links page references to the source bookmarks", :aggregate_failures do
      targets = body.xpath(".//w:bookmarkStart").map { |b| b["w:name"] }
      fields = body.xpath(".//w:fldSimple").map { |f| f["w:instr"].split }
      expect(targets.size).to eq(2)
      expect(fields.select { |f| f.first == "PAGEREF" })
        .to match_array(targets.map { |name| ["PAGEREF", name] })
    end

    context "with repeated primary and secondary terms" do
      let(:source) do
        terms = "((圧力)) (((圧力,絶対))) ((Pressure))"
        presentation_index("#{terms}\n\n== B\n\n#{terms}\n\n== C\n\n#{terms}")
      end

      it "puts separators only between the page fields after the tab" do
        expect(entry_lines).to eq(%w[圧力 絶対 Pressure].map do |term|
          "#{term}\tPAGEREF, PAGEREF, PAGEREF"
        end)
      end
    end

    context "with an index page range" do
      let(:source) do
        presentation_index(<<~ADOC)
          index-range:rng[((Ranged term))] start

          == B

          middle

          == C

          end [[rng]]here
        ADOC
      end

      it "links both endpoints with an en dash", :aggregate_failures do
        bookmarks = body.xpath(".//w:bookmarkStart").map { |b| b["w:name"] }
        fields = body.xpath("w:p/w:fldSimple").map { |f| f["w:instr"].split }
        expect(bookmarks).to match([a_kind_of(String), "rng"])
        expect(fields).to eq(bookmarks.map { |name| ["PAGEREF", name] })
        expect(entry_lines).to eq(["Ranged term\tPAGEREF–PAGEREF"])
      end
    end

    context "with a nested range and an unrendered endpoint" do
      let(:source) do
        <<~XML
          <jis-standard xmlns="https://www.metanorma.org/ns/jis" type="presentation">
            <sections><clause><p>
              <bookmark id="first"/>A<bookmark id="last"/>B<bookmark id="next"/>C
            </p></clause></sections>
            <indexsect><ul><li>Parent<ul>
              <li>Child, <xref target="first" to="last"/>, <xref target="next" to="missing"/></li>
            </ul></li></ul></indexsect>
          </jis-standard>
        XML
      end

      it "keeps the range and the next start without a dangling field",
         :aggregate_failures do
        fields = body.xpath("w:p/w:fldSimple").map do |f|
          f["w:instr"].split.last
        end
        expect(fields).to eq(%w[first last next])
        expect(entry_lines).to eq(["Parent", "Child\tPAGEREF–PAGEREF, PAGEREF"])
      end
    end

    context "with nested Japanese and Latin entries" do
      let(:source) do
        presentation_index(<<~ADOC)
          本文 (((圧力,絶対圧力))) (((圧力,ゲージ圧力,詳細))) (((Pressure,absolute,detail)))
        ADOC
      end

      def style_indent(para)
        id = para.at_xpath("w:pPr/w:pStyle")["w:val"]
        path = "//w:style[@w:styleId='#{id}']/w:pPr/w:ind"
        package.fetch("styles").at_xpath(path)["w:left"].to_i
      end

      def indent_offsets
        styled_paragraphs.filter_map do |para, name|
          next unless name.start_with?("索引用語")

          base = style_indent(para)
          left = para.at_xpath("w:pPr/w:ind")&.[]("w:left")
          [para.xpath("w:r/w:t").map(&:text).join, (left || base).to_i - base]
        end.to_h
      end

      it "adds each level of indentation to the term style's left indent" do
        expect(indent_offsets).to eq(
          "圧力" => 0, "ゲージ圧力" => 360, "詳細" => 720, "絶対圧力" => 360,
          "Pressure" => 0, "absolute" => 360, "detail" => 720
        )
      end
    end

    context "with secondary and tertiary terms" do
      let(:source) do
        presentation_index(<<~ADOC)
          本文 (((圧力,絶対圧力))) (((圧力,ゲージ圧力))) (((Pressure, absolute, detail)))
        ADOC
      end

      def nested_entries
        styled_paragraphs.filter_map do |para, name|
          next unless name.start_with?("索引用語")

          fields = para.xpath("w:fldSimple").map { |f| f["w:instr"].split }
          [para.xpath("w:r/w:t").map(&:text).join.strip, fields]
        end
      end

      def expected_entries
        refs = body.xpath(".//w:bookmarkStart").map do |bookmark|
          ["PAGEREF", bookmark["w:name"]]
        end
        [
          ["圧力", []],
          ["ゲージ圧力", [refs.fetch(1)]],
          ["絶対圧力", [refs.fetch(0)]],
          ["Pressure", []],
          ["absolute", []],
          ["detail", [refs.fetch(2)]],
        ]
      end

      it "keeps each child under its parent with its own page reference" do
        expect(nested_entries).to eq(expected_entries)
      end
    end

    context "with formatted terms" do
      let(:source) do
        presentation_index("((_italic term_)) ((H~2~O)) ((m^2^))")
      end

      def formatted_text(path)
        styled_paragraphs.flat_map do |para, _|
          para.xpath("w:r[w:rPr/#{path}]/w:t").map(&:text)
        end
      end

      it "keeps italics, subscripts and superscripts", :aggregate_failures do
        expect(styled_terms.map(&:first)).to include("italic term", "H2O", "m2")
        expect(formatted_text("w:i")).to eq(["italic term"])
        expect(formatted_text("w:vertAlign[@w:val='subscript']")).to eq(["2"])
        expect(formatted_text("w:vertAlign[@w:val='superscript']")).to eq(["2"])
      end
    end

    context "with see and see also references" do
      let(:source) do
        presentation_index(<<~ADOC)
          Alpha index:see[Alpha,Beta] and index:also[Gamma,Delta] text ((Beta))
        ADOC
      end

      it "keeps the Japanese reference labels between the English terms" do
        expect(styled_terms).to include(
          ["Alpha, 参照 Beta", "索引用語（英語）"],
          ["Gamma, 追加参照 Delta", "索引用語（英語）"],
        )
      end
    end

    context "with a page reference and a see also reference" do
      let(:source) { presentation_index("((圧力)) index:also[圧力,温度] ((温度))") }

      it "keeps a single separator before the see also label" do
        expect(entry_lines).to include("圧力, 追加参照 温度\tPAGEREF")
      end
    end

    context "with an indexed annex title" do
      let(:source) do
        presentation_index("[appendix]\n== Annex ((Annextitle))\n\nText")
      end

      it "references only the rendered heading", :aggregate_failures do
        expect(entry_lines).to eq(["Annextitle\tPAGEREF"])
        target = body.at_xpath("w:p/w:fldSimple")["w:instr"].split.last
        expect(bookmarked_text(target)).to contain_exactly(/Annex Annextitle/)
      end
    end

    context "with index targets in content omitted from the document" do
      let(:source) { presentation_index(omitted_blocks) }

      it "retains entries and emits only resolvable page fields",
         :aggregate_failures do
        expect(styled_terms.map(&:first)).to include(*omitted_terms)
        names = body.xpath(".//w:bookmarkStart").map { |b| b["w:name"] }
        expect(index_targets - names).to be_empty
        expect(entry_lines).to include("Captionterm")
      end

      def index_targets
        styled_paragraphs.flat_map do |para, _|
          para.xpath("w:fldSimple").map { |field| field["w:instr"].split.last }
        end
      end

      def omitted_terms
        %w[Captionterm Figterm Tblfn Notelist Exlist Qlist Altterm Termnote
           Termex Deflist Refterm Bibterm]
      end
    end
  end

  def omitted_blocks
    <<~ADOC
      .Title ((Captionterm))
      |===
      |Cell footnote:[((Tblfn)) f] |b
      |===

      [NOTE]
      ====
      * ((Notelist)) two
      ====

      .Example ((Figterm))
      [example]
      ====
      * ((Exlist)) three
      ====

      [quote]
      ____
      * ((Qlist)) four
      ____

      [bibliography]
      == Normative references

      ((Refterm)) r

      == Terms and definitions

      === Pressure
      alt:[((Altterm))]

      Definition

      * ((Deflist)) five

      NOTE: ((Termnote)) n

      [example]
      ====
      ((Termex)) e
      ====

      [bibliography]
      == Bibliography

      ((Bibterm)) r
    ADOC
  end

  def bookmarked_text(target)
    body.xpath(".//w:bookmarkStart[@w:name='#{target}']").map do |bookmark|
      bookmark.parent.xpath("w:r/w:t").map(&:text).join
    end
  end

  def indexed_blocks
    <<~ADOC
      WARNING: ((Warnterm)) w

      [IMPORTANT]
      ====
      ((Impterm)) i
      ====

      NOTE: ((Noteterm)) n

      * ((Listterm)) x
      ** ((Nestedterm)) y

      NOTE: ((Listnote)) z

      |===
      |((Cellterm)) |b
      |===

      === ((Headterm)) title

      ((Keyterm)):: ((Valterm)) d

      [example]
      ====
      ((Exampleterm)) e
      ====

      [quote]
      ____
      ((Quoteterm)) q
      ____

      Callout footnote:[((Footterm)) f]

      == Terms and definitions

      === ((圧力))

      ((Deftermx)) definition
    ADOC
  end

  context "with indexed terms outside plain paragraphs" do
    # Render once so every source shares the same bookmark ID space.
    # rubocop:disable-next RSpec/BeforeAfterAll
    before(:context) do
      @indexed_package = render_package(presentation_index(indexed_blocks))
    end

    attr_reader :indexed_package

    let(:package) { indexed_package }

    def page_targets(term)
      body.xpath("w:p[w:fldSimple]").filter_map do |para|
        next unless para.xpath("w:r/w:t").map(&:text).join == term

        para.at_xpath("w:fldSimple")["w:instr"].split
      end
    end

    %w[Warnterm Impterm Listterm Nestedterm Listnote Noteterm Cellterm
       Headterm Keyterm Valterm Exampleterm Quoteterm Footterm 圧力
       Deftermx].each do |term|
      it "links #{term} to its source paragraph", :aggregate_failures do
        fields = page_targets(term)
        expect(fields).to match([["PAGEREF", a_kind_of(String)]])
        source_text = term == "Footterm" ? "Callout" : term
        expect(bookmarked_text(fields.dig(0, 1)))
          .to contain_exactly(a_string_including(source_text))
      end
    end

    it "pairs bookmark starts and ends with unique document IDs" do
      starts = body.xpath(".//w:bookmarkStart").map { |b| b["w:id"] }
      ends = body.xpath(".//w:bookmarkEnd").map { |b| b["w:id"] }
      expect([starts.uniq.size, ends]).to eq([15, starts])
    end
  end

  context "without an index" do
    let(:index) { "" }

    it "omits the index section" do
      expect(body.xpath("w:p").map(&:text)).to eq(["Scope"])
    end
  end
end
