# frozen_string_literal: true

require "spec_helper"
require "uniword"
require "metanorma/document"

RSpec.describe Metanorma::Jis::Docx::Renderers::DefinitionListRenderer do # rubocop:disable RSpec/SpecFilePathFormat
  let(:doc) { Uniword::Builder::DocumentBuilder.new }
  let(:resolver) { Metanorma::Jis::Docx::StyleResolver.new }
  let(:table) { doc.model.body.tables.first }
  let(:list) do
    Metanorma::Document::Components::Lists::DefinitionList.from_xml(<<~XML)
      <dl>
        <fmt-name><span>Symbols</span></fmt-name>
        <dt>Radius <em>r</em></dt>
        <dd><p>Half the <strong>diameter</strong></p><p>In metres</p></dd>
        <dt>Area</dt>
        <dd><p>Surface measure</p></dd>
      </dl>
    XML
  end

  before do
    described_class.new(doc: doc, resolver: resolver).render(list)
  end

  def terms
    table.rows.map { |row| row.cells.first.paragraphs.first }
  end

  def bodies
    table.rows.map { |row| row.cells.last.paragraphs }
  end

  it "renders one table" do
    expect(doc.model.body.tables.size).to eq(1)
  end

  it "disables the outer and inner table borders" do
    borders = table.properties.table_borders
    sides = %i[top bottom left right inside_h inside_v]
    expect(sides.map { |side| borders.public_send(side).val }).to all(eq("nil"))
  end

  it "renders two cells per entry" do
    expect(table.rows.map { |row| row.cells.size }).to eq([2, 2])
  end

  it "pairs each term with its definition in source order" do
    definitions = bodies.map { |paragraphs| paragraphs.map(&:text) }
    expect(terms.map(&:text).zip(definitions))
      .to eq([["Radius r", ["Half the diameter", "In metres"]],
              ["Area", ["Surface measure"]]])
  end

  it "uses the term style in the first column" do
    expect(terms.map { |p| p.style.value })
      .to all(eq(resolver.lookup(:definition_term)))
  end

  it "uses the body style for every definition paragraph" do
    expect(bodies.flatten.map { |p| p.style.value })
      .to all(eq(resolver.lookup(:definition_body)))
  end

  it "renders the formatted list title" do
    expect(doc.model.body.paragraphs.map(&:text)).to eq(["Symbols"])
  end

  it "preserves emphasis in the term" do
    expect(terms.first.runs.last.properties.italic.value).to be(true)
  end

  it "preserves strong text in the definition" do
    expect(bodies.first.first.runs.last.properties.bold.value).to be(true)
  end

  context "with inline content and paragraphs in the same definition" do
    let(:list) do
      Metanorma::Document::Components::Lists::DefinitionList.from_xml(<<~XML)
        <dl>
          <dt>Length</dt>
          <dd><em>Required</em><p>In metres</p><strong>Exact</strong><em>!</em></dd>
        </dl>
      XML
    end

    it "keeps inline groups and paragraphs in source order" do
      expect(bodies.first.map(&:text))
        .to eq(["Required", "In metres", "Exact!"])
    end

    it "preserves emphasis on direct inline content" do
      expect(bodies.first.first.runs.first.properties.italic.value).to be(true)
    end
  end

  context "with inline content directly inside dd and no title" do
    let(:list) do
      Metanorma::Document::Components::Lists::DefinitionList.from_xml(
        "<dl><dt>Area</dt><dd><em>Surface measure</em></dd></dl>",
      )
    end

    it "renders the inline definition" do
      expect(bodies.first.first.text).to eq("Surface measure")
    end

    it "omits the title paragraph" do
      expect(doc.model.body.paragraphs).to be_empty
    end
  end
end
