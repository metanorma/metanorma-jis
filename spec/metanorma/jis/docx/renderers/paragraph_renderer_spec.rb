# frozen_string_literal: true

require "spec_helper"
require "uniword"
require "metanorma/document"

RSpec.describe Metanorma::Jis::Docx::Renderers::ParagraphRenderer do
  let(:doc) { Uniword::Builder::DocumentBuilder.new }
  let(:resolver) { Metanorma::Jis::Docx::StyleResolver.new }
  let(:registry) do
    Metanorma::Jis::Docx::Renderers::Registry.new(doc: doc, resolver: resolver)
  end

  def render(xml)
    node = Metanorma::Document::Components::Paragraphs::ParagraphBlock.from_xml(xml)
    registry.render(node).model
  end

  it "renders a link inside emphasis" do
    para = render('<p><em><link target="https://example.com">Site</link></em></p>')
    expect(para.text).to eq("Site")
  end

  it "renders inline code inside strong text" do
    expect(render("<p><strong><tt>x</tt></strong></p>").text).to eq("x")
  end

  it "renders LaTeX and displayed stems between words" do
    para = render(<<~XML.delete("\n"))
      <p>Let <stem><latexmath>x^2</latexmath></stem>
       equal <fmt-stem><semx element="stem">y</semx></fmt-stem>.</p>
    XML
    expect(para.text).to eq("Let x^2 equal y.")
  end

  def references_xml
    <<~XML.delete("\n")
      <p>See <xref target="c1" id="x">this clause</xref>
      <semx element="xref" source="x"><fmt-xref target="c1">this clause</fmt-xref></semx>,
       <eref bibitemid="r1" id="e">the standard</eref>
      <semx element="eref" source="e"><fmt-xref target="r1">the standard</fmt-xref></semx>
       and <xref target="c2" id="y"/>
      <semx element="xref" source="y"><fmt-xref target="c2">Clause 2</fmt-xref></semx>.</p>
    XML
  end

  it "renders explicit and generated reference labels once" do
    expect(render(references_xml).text)
      .to eq("See this clause, the standard and Clause 2.")
  end

  it "keeps a standalone reference beside another source's presentation" do
    para = render(<<~XML.delete("\n"))
      <p><xref target="c1" id="one">A</xref>
      <semx element="xref" source="two"><fmt-xref target="c2">B</fmt-xref></semx></p>
    XML
    expect(para.text).to eq("AB")
  end

  def concept_xml
    <<~XML.delete("\n")
      <p><concept id="c"><refterm>term</refterm><renderterm>rendered</renderterm>
      <xref target="definition"/></concept>
      <fmt-concept><semx element="concept" source="c"><em>rendered</em></semx></fmt-concept></p>
    XML
  end

  it "uses the formatted concept without its lookup term or semantic text" do
    expect(render(concept_xml).text).to eq("rendered")
  end
end
