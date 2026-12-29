# frozen_string_literal: true

require "spec_helper"
require "metanorma/jis"
require "uniword"

RSpec.describe "JIS DOCX clause order", type: :feature do
  let(:doc) { Uniword::Builder::DocumentBuilder.new }
  let(:resolver) { Metanorma::Jis::Docx::StyleResolver.new }
  let(:content) do
    <<~XML
      <title>Semantic title</title>
      <fmt-title>Rendered title</fmt-title>
      <p>Before</p>
      <pagebreak orientation="landscape"/>
      <table><tbody><tr><td>Table body</td></tr></tbody></table>
      <pagebreak orientation="portrait"/>
      <p>After</p>
    XML
  end
  let(:model) do
    Metanorma::Jis::Docx::Model::Root.from_xml(<<~XML)
      <jis-standard xmlns="https://www.metanorma.org/ns/jis">
        #{sections}
      </jis-standard>
    XML
  end

  def registry
    Metanorma::Jis::Docx::Renderers::Registry.new(doc: doc, resolver: resolver)
  end

  def ordered_sequence
    [["p", "Rendered title"], ["p", "Before"], ["p", :pagebreak],
     ["tbl", "Table body"], ["p", :pagebreak], ["p", "After"]]
  end

  def body_sequence
    xml = Moxml.new.parse(doc.model.to_xml)
    xml.xpath("//*[local-name()='body']/*").map do |block|
      [block.name, block_content(block)]
    end
  end

  def block_content(block)
    breaks = block.xpath(".//*[local-name()='br' and " \
                         "@*[local-name()='type']='page']")
    return :pagebreak if breaks.any?

    block.xpath(".//*[local-name()='t']").map(&:text).join
  end

  shared_examples "ordered clause content" do
    it "keeps paragraphs, page breaks and the table in source order" do
      registry.render(model.sections) if model.sections
      Array(model.annex).each { |annex| registry.render(annex) }

      expect(body_sequence).to eq(ordered_sequence)
    end
  end

  context "with a body clause" do
    let(:sections) { "<sections><clause>#{content}</clause></sections>" }

    it_behaves_like "ordered clause content"

    it "preserves the page-break orientations in the model" do
      expect(model.sections.clause.first.pagebreak.map(&:orientation))
        .to eq(%w[landscape portrait])
    end
  end

  context "with an annex" do
    let(:sections) { "<annex>#{content}</annex>" }

    it_behaves_like "ordered clause content"

    it "preserves the page-break orientations in the model" do
      expect(model.annex.first.pagebreak.map(&:orientation))
        .to eq(%w[landscape portrait])
    end
  end

  context "with a nested clause between paragraphs" do
    let(:sections) do
      <<~XML
        <sections><clause>
          <p>Outer before</p>
          <clause>#{content}</clause>
          <p>Outer after</p>
        </clause></sections>
      XML
    end

    it "renders the nested clause at its position in the parent" do
      registry.render(model.sections)

      expect(body_sequence)
        .to eq([["p", "Outer before"], *ordered_sequence, ["p", "Outer after"]])
    end
  end

  context "with blocks whose renderers append their own output" do
    let(:sections) do
      <<~XML
        <sections><clause>
          <p>Before</p>
          <note><p>Note text</p></note>
          <p>After</p>
        </clause></sections>
      XML
    end

    it "adds each block to the body exactly once" do
      registry.render(model.sections)

      expect(body_sequence)
        .to eq([["p", "Before"], ["p", "注記　Note text"], ["p", "After"]])
    end
  end

  context "with a clause inside an annex" do
    let(:sections) { "<annex><clause>#{content}</clause></annex>" }

    it_behaves_like "ordered clause content"
  end

  context "with a programmatically built clause" do
    let(:node) do
      section = Metanorma::Jis::Docx::Model::Sections::JisClauseSection
      section.new.tap do |clause|
        clause.paragraphs = [
          Metanorma::Document::Components::Paragraphs::ParagraphBlock
            .from_xml("<p>Constructed paragraph</p>"),
        ]
      end
    end

    it "renders without recorded element order" do
      registry.render(node)

      expect(body_sequence).to eq([["p", "Constructed paragraph"]])
    end
  end
end
