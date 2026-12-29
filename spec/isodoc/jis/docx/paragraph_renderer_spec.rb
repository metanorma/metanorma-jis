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
end
