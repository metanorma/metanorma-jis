# frozen_string_literal: true

require "spec_helper"
require "metanorma/jis"
require "nokogiri"
require "uniword"
require "metanorma/document"

RSpec.describe Metanorma::Jis::Docx::Renderers::NoteRenderer do
  let(:doc) { Uniword::Builder::DocumentBuilder.new }
  let(:resolver) { Metanorma::Jis::Docx::StyleResolver.new }
  let(:note_block) { note_from_hash("Note body text") }

  def note_from_hash(*paragraphs)
    Metanorma::Document::Components::Blocks::NoteBlock.from_hash(
      "content" => paragraphs.map { |text| { "text" => [text] } },
    )
  end

  it "deserializes successive note paragraphs in order" do
    note = note_from_hash("First", "Second")
    expect(note.content.map(&:text)).to eq([["First"], ["Second"]])
  end

  it "renders the note with its content paragraphs" do
    described_class.new(doc: doc, resolver: resolver).render(note_block)
    texts = doc.model.body.paragraphs.flat_map do |p|
      p.runs.flat_map { |r| Array(r.text).map(&:content) }
    end.compact
    expect(texts.join).to include("注記")
    expect(texts.join).to include("Note body text")
  end

  context "with a strong standard number" do
    let(:note_block) do
      Metanorma::Document::Components::Blocks::NoteBlock.from_xml(
        "<note><p><strong>ISO 1234:2020</strong> applies.</p></note>",
      )
    end

    let(:xml) do
      described_class.new(doc: doc, resolver: resolver).render(note_block)
      Nokogiri::XML(doc.model.body.paragraphs.first.to_xml)
    end

    it "keeps the note paragraph style" do
      expect(xml.at_xpath("//w:pStyle/@w:val").value)
        .to eq(resolver.lookup(:note))
    end

    it "applies 強調 only to the standard number", :aggregate_failures do
      runs = xml.xpath("//w:r")
      expect(runs.map { |run| run.at_xpath("w:t").text })
        .to eq(["注記　", "ISO 1234:2020", " applies."])
      expect(runs.map { |run| run.at_xpath("w:rPr/w:rStyle/@w:val")&.value })
        .to eq([nil, resolver.lookup(:emphasis), nil])
    end
  end
end
