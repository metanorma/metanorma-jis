# frozen_string_literal: true

require "spec_helper"
require "metanorma/jis"
require "nokogiri"
require "tmpdir"
require "uniword"
require "zip"

# rubocop:disable-next RSpec/MultipleDescribes
RSpec.describe "JIS DOCX preface", type: :feature do
  let(:xml) do
    <<~XML
      <jis-standard xmlns="https://www.metanorma.org/ns/jis" type="presentation">
        <boilerplate>
          <copyright-statement><clause><p>原案作成者</p></clause></copyright-statement>
          <feedback-statement><p>この規格への意見</p></feedback-statement>
        </boilerplate>
        <preface>
          <foreword>
            <title>Foreword</title>
            <fmt-title><semx element="title">まえがき</semx></fmt-title>
            <p>この規格は，<strong>産業標準化法</strong>に基づきます。</p>
            <p>改正の経緯</p>
          </foreword>
          <clause type="toc"><fmt-title>目　次</fmt-title></clause>
        </preface>
        <sections><clause><title>1 適用範囲</title><p>本文</p></clause></sections>
      </jis-standard>
    XML
  end

  let(:document) do
    Dir.mktmpdir do |dir|
      path = File.join(dir, "preface.docx")
      Metanorma::Jis::Docx::Adapter.new.convert(xml, path)
      Uniword::DocumentFactory.from_file(path)
    end
  end

  let(:styles) do
    document.styles_configuration.styles.select(&:paragraph_style?)
      .to_h { |style| [style.styleId, style.name.val] }
  end

  let(:rendered_paragraphs) { styled(document.body.paragraphs) }

  let(:expected) do
    [
      %w[原案作成者 まえがき段落],
      %w[この規格への意見 まえがき段落],
      %w[まえがき まえがき見出し],
      %w[この規格は，産業標準化法に基づきます。 まえがき段落],
      %w[改正の経緯 まえがき段落],
      ["目　次", "目次見出し"],
      %w[ページ 目次ページ],
      :section_break,
      ["1 適用範囲", "序文"],
      %w[本文 段落],
    ]
  end

  # An empty, unstyled paragraph carries each section break.
  def styled(paragraphs)
    paragraphs.map do |para|
      next :section_break if section_break?(para)

      [para.text, styles.fetch(para.style.value)]
    end
  end

  def section_break?(para)
    para.text.empty? && !para.properties&.section_properties.nil?
  end

  it "styles the boilerplate, foreword and contents before clause 1" do
    expect(rendered_paragraphs).to eq(expected)
  end

  def presentation(source)
    semantic = Asciidoctor.convert(<<~ADOC, *OPTIONS)
      = Document title
      Author
      :docfile: test.adoc
      :nodoc:
      :novalid:
      :no-isobib:
      :language: ja
      :docnumber: 1234
      :copyright-year: 2024
      #{source}

      == 適用範囲

      本文
    ADOC
    IsoDoc::Jis::PresentationXMLConvert.new(presxml_options)
      .convert("test", semantic, true)
  end

  # Each of the four cover faces closes its own section. A later break
  # separates the preface from the body.
  def body_paragraphs
    paragraphs = document.body.paragraphs
    breaks = paragraphs.select { |para| section_break?(para) }
    cover_end = paragraphs.index { |para| para.equal?(breaks.fetch(3)) }
    paragraphs.drop(cover_end + 1)
  end

  def body_texts
    body_paragraphs.map(&:text)
  end

  def styled_body
    styled(body_paragraphs)
  end

  context "with an executive summary" do
    let(:xml) do
      presentation(<<~ADOC)
        :doctype: japanese-industrial-standard

        .Foreword
        FORETEXT

        [.preface]
        == Executive Summary

        EXECTEXT
      ADOC
    end

    it "places the localized executive summary between foreword and contents" do
      expect(styled_body).to start_with(
        %w[まえがき まえがき見出し], %w[FORETEXT まえがき段落],
        %w[エグゼクティブサマリー まえがき見出し], %w[EXECTEXT まえがき段落],
        ["目　次", "目次見出し"]
      )
    end
  end

  context "with a note before the clauses" do
    let(:xml) do
      presentation(<<~ADOC)
        :doctype: japanese-industrial-standard

        [NOTE,beforeclauses=true]
        ====
        BEFORENOTE
        ====

        .Foreword
        FORETEXT
      ADOC
    end

    it "renders the direct preface note before the foreword" do
      expect(styled_body).to start_with(
        ["注記　BEFORENOTE", "注記１"], %w[まえがき まえがき見出し], %w[FORETEXT まえがき段落]
      )
    end
  end

  def repeated_block
    <<~XML
      <jis-standard xmlns="https://www.metanorma.org/ns/jis" type="presentation">
        <preface>
          #{yield 'Direct'}
          <foreword><p>Intro</p>#{yield 'Foreword'}</foreword>
        </preface>
        <sections><clause>#{yield 'Body'}</clause></sections>
      </jis-standard>
    XML
  end

  context "with admonitions in the preface and foreword" do
    let(:xml) do
      repeated_block do |text|
        <<~XML
          <admonition type="important">
            <fmt-name>重要</fmt-name><p>#{text}</p>
          </admonition>
        XML
      end
    end

    it "uses the body admonition label and style in both positions" do
      expect(rendered_paragraphs).to eq(
        [["IMPORTANT　Direct", "注記１（番号付き）"], %w[まえがき まえがき見出し],
         %w[Intro まえがき段落], ["IMPORTANT　Foreword", "注記１（番号付き）"],
         :section_break, ["IMPORTANT　Body", "注記１（番号付き）"]],
      )
    end
  end

  context "with quotes in the preface and foreword" do
    let(:xml) do
      repeated_block { |text| "<quote><p>#{text}</p></quote>" }
    end

    it "uses the body quote style in both positions" do
      expect(rendered_paragraphs).to eq(
        [%w[Direct Quote], %w[まえがき まえがき見出し], %w[Intro まえがき段落],
         %w[Foreword Quote], :section_break, %w[Body Quote]],
      )
    end
  end

  context "with paragraph roles in the preface" do
    let(:xml) do
      <<~XML
        <jis-standard xmlns="https://www.metanorma.org/ns/jis" type="presentation">
          <preface>
            <foreword displayorder="3">
              <p class="noindent">NOIND</p>
              <p>Ordinary</p>
            </foreword>
            <note displayorder="1"><p>First</p></note>
            <p displayorder="2">Second</p>
            <clause displayorder="4">
              <p type="floating-title"><semx element="floating-title">Floaty</semx></p>
              <p>Following</p>
            </clause>
          </preface>
          <sections><clause><p class="noindent">NOIND</p></clause></sections>
        </jis-standard>
      XML
    end

    it "orders direct blocks alongside preface sections" do
      expect(rendered_paragraphs).to start_with(
        ["注記　First", "注記１"], %w[Second まえがき段落], %w[まえがき まえがき見出し]
      )
    end

    it "uses the same no-indent style in the foreword and body" do
      expect(rendered_paragraphs.count(%w[NOIND 字下げなし段落])).to eq(2)
    end

    it "distinguishes a floating title from ordinary preface text" do
      expect(rendered_paragraphs).to include(
        %w[Ordinary まえがき段落], %w[Floaty くくり見出し], %w[Following まえがき段落]
      )
    end
  end

  context "with an abstract and acknowledgements" do
    let(:xml) do
      presentation(<<~ADOC)
        :doctype: japanese-industrial-standard

        .Foreword
        FOREWORD TEXT

        [abstract]
        == Abstract

        ABSTRACT TEXT

        [acknowledgements]
        == Acknowledgements

        ACK TEXT
      ADOC
    end

    it "renders the localized sections between the cover and clause 1",
       :aggregate_failures do
      expect(body_texts).to start_with("はじめに", "ABSTRACT TEXT",
                                       "まえがき", "FOREWORD TEXT",
                                       "謝　辞", "ACK TEXT", "目　次", "ページ")
      expect(body_texts.last).to eq("本文")
    end
  end

  context "when preface display order differs from XML order" do
    let(:xml) do
      <<~XML
        <jis-standard xmlns="https://www.metanorma.org/ns/jis" type="presentation">
          <preface>
            <acknowledgements displayorder="3">
              <fmt-title>謝辞</fmt-title><p>ACK</p>
            </acknowledgements>
            <abstract displayorder="1">
              <fmt-title>要約</fmt-title><p>ABSTRACT</p>
            </abstract>
            <foreword displayorder="2"><p>FOREWORD</p></foreword>
          </preface>
        </jis-standard>
      XML
    end

    it "styles the supplied headings and paragraphs in display order" do
      expect(rendered_paragraphs).to eq(
        [%w[要約 まえがき見出し], %w[ABSTRACT まえがき段落],
         %w[まえがき まえがき見出し], %w[FOREWORD まえがき段落],
         %w[謝辞 まえがき見出し], %w[ACK まえがき段落]],
      )
    end
  end

  context "when a preface block has no display order" do
    let(:xml) do
      <<~XML
        <jis-standard xmlns="https://www.metanorma.org/ns/jis" type="presentation">
          <preface>
            <p displayorder="2">Before</p>
            <sourcecode><body>code</body></sourcecode>
            <p displayorder="1">After</p>
          </preface>
        </jis-standard>
      XML
    end

    it "keeps all blocks in XML order" do
      expect(document.body.paragraphs.map(&:text)).to eq(%w[Before code After])
    end
  end

  context "with an amendment foreword" do
    let(:xml) do
      presentation(<<~ADOC)
        :doctype: amendment
        :updates: JIS X 1:2000
        :amendment-number: 1

        .Foreword
        AMENDMENT FOREWORD
      ADOC
    end

    it "places the foreword between the cover and the amendment opening" do
      order = ["まえがき", "AMENDMENT FOREWORD", "追補1の序文",
               "X 1:2000を，次のように改正する。", "（以下，改正内容）", "本文"]
      expect(body_texts.select { |text| order.include?(text) }).to eq(order)
    end
  end

  context "with another named preface clause" do
    let(:xml) do
      presentation(<<~ADOC)

        [preface]
        == まえがき

        sub text

        [preface]
        == Custom preface

        custom text
      ADOC
    end

    it "renders the presentation heading immediately before its text" do
      expect(body_texts.each_cons(3).to_a)
        .to include(["sub text", "Custom preface", "custom text"])
    end
  end
end

# rubocop:disable-next RSpec/SpecFilePathFormat
RSpec.describe Metanorma::Jis::Docx::Adapter do
  let(:parts) do
    fixture = File.expand_path("../../../fixtures/jis_jdt2026_blocks.xml",
                               __dir__)
    Dir.mktmpdir do |dir|
      path = File.join(dir, "blocks.docx")
      described_class.new.convert(fixture, path)
      Zip::File.open(path) do |zip|
        %w[document styles].map do |part|
          Nokogiri::XML(zip.read("word/#{part}.xml"))
        end
      end
    end
  end
  let(:body) { parts.first.at_xpath("//w:body") }
  let(:styles) { parts.last }

  let(:expected_paragraphs) do
    [
      ["寸法", "くくり見出し"],
      ["記号の意味は，次のとおりとする。", "字下げなし段落"],
      ["\u00A0", "レイアウト調整用"],
    ]
  end

  let(:expected_rows) do
    [
      [["r", "定義リスト"], ["半径", "定義リスト"]],
      [["d", "定義リスト"], ["直径", "定義リスト"]],
    ]
  end

  def styled_text(paragraph)
    id = paragraph.at_xpath("w:pPr/w:pStyle/@w:val").value
    name = styles.at_xpath("//w:style[@w:styleId='#{id}']/w:name/@w:val")
    [paragraph.text, name.value]
  end

  def definition_rows
    body.xpath("w:tbl/w:tr").map do |row|
      row.xpath("w:tc").map { |cell| styled_text(cell.at_xpath("w:p")) }
    end
  end

  it "writes the JDT2026 blocks and their styles", :aggregate_failures do
    expect(body.xpath("w:p | w:tbl").map(&:name)).to eq(%w[p p p tbl])
    expect(body.xpath("w:p").map { |p| styled_text(p) })
      .to eq(expected_paragraphs)
    expect(definition_rows).to eq(expected_rows)
  end
end
