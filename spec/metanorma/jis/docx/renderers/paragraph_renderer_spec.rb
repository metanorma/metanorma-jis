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
end
