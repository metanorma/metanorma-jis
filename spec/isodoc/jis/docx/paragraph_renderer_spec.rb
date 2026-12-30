# frozen_string_literal: true

require "spec_helper"
require "metanorma/jis"
require "uniword"
require "metanorma/document"

# This DOCX renderer lives under Metanorma::Jis in the IsoDoc spec tree.
# rubocop:disable-next RSpec/SpecFilePathFormat
RSpec.describe Metanorma::Jis::Docx::Renderers::ParagraphRenderer do
  let(:doc) { Uniword::Builder::DocumentBuilder.new }
  let(:resolver) { Metanorma::Jis::Docx::StyleResolver.new }
  let(:renderer) { described_class.new(doc: doc, resolver: resolver) }

  def rendered_style(xml)
    node = Metanorma::Document::Components::Paragraphs::ParagraphBlock.from_xml(xml)
    renderer.render(node)
    doc.model.body.paragraphs.first.style
  end

  it "uses 字下げなし段落 for Standoc's noindent role" do
    expect(rendered_style('<p type="noindent">Text</p>'))
      .to eq(resolver.paragraph_style(:body_text_noindent))
  end

  it "uses くくり見出し for a group heading" do
    expect(rendered_style('<p type="group-heading">Title</p>'))
      .to eq(resolver.paragraph_style(:group_heading))
  end

  it "recognizes the no-indent role in the paragraph class" do
    expect(rendered_style('<p class="no-indent">Text</p>'))
      .to eq(resolver.paragraph_style(:body_text_noindent))
  end

  it "uses body text for a plain paragraph" do
    expect(rendered_style("<p>Text</p>"))
      .to eq(resolver.paragraph_style(:body_text))
  end

  it "falls back to body text for an unknown class" do
    expect(rendered_style('<p class="custom">Text</p>'))
      .to eq(resolver.paragraph_style(:body_text))
  end

  def rendered_text(content)
    rendered_style(<<~XML.strip)
      <p type="floating-title"><semx element="floating-title">#{content}</semx></p>
    XML
    doc.model.body.paragraphs.first.text
  end

  def links
    <<~XML.delete("\n")
      <link id="l" target="a">See details</link>
      <semx element="link" source="l"><fmt-link target="a">
      <span>See <em>details</em></span></fmt-link></semx> or <link target="b">more</link>
    XML
  end

  def references_and_math
    <<~XML.delete("\n")
      <xref id="x" target="s">source</xref>
      <semx source="x"><fmt-xref target="s"><span>Clause 1</span></fmt-xref></semx>
       <semx><fmt-eref><span>JIS <strong>X</strong></span></fmt-eref></semx>
       <stem id="m"><asciimath>x</asciimath></stem>
      <fmt-stem><semx source="m"><math xmlns="http://www.w3.org/1998/Math/MathML">
      <mi>x</mi><mo>&lt;</mo><mi>y</mi></math></semx></fmt-stem>
    XML
  end

  it "renders a link's presentation label once and keeps unpaired links" do
    expect(rendered_text(links)).to eq("See details or more")
  end

  it "keeps nested text in formatted references and math" do
    expect(rendered_text(references_and_math)).to eq("Clause 1 JIS X x<y")
  end
end
