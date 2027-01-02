# frozen_string_literal: true

require "spec_helper"
require "metanorma/jis"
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
end
