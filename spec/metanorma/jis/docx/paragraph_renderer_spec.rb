# frozen_string_literal: true

require "spec_helper"
require "metanorma/jis"
require "metanorma/document"
require "uniword"

# The spec path follows the library's metanorma/ directory.
RSpec.describe Metanorma::Jis::Docx::Renderers::ParagraphRenderer do # rubocop:disable RSpec/SpecFilePathFormat
  let(:doc) { Uniword::Builder::DocumentBuilder.new }
  let(:template) do
    Uniword.load(Metanorma::Jis::Docx::StyleMapping.template_path)
  end
  let(:resolver) { Metanorma::Jis::Docx::StyleResolver.new.for_template(template) }
  let(:renderer) { described_class.new(doc: doc, resolver: resolver) }
  let(:style_names) do
    template.styles_configuration.styles.select(&:paragraph_style?)
      .to_h { |style| [style.styleId, style.name.val] }
  end

  def render(xml)
    paragraph = Metanorma::Document::Components::Paragraphs::ParagraphBlock
    renderer.render(paragraph.from_xml(xml))
    result = doc.model.body.paragraphs.last
    [result.text, style_names.fetch(result.style)]
  end

  it "uses 段落 for normal paragraphs" do
    expect(render("<p>Body</p>")).to eq(["Body", "段落"])
  end

  it "uses 字下げなし段落 for noindent paragraphs" do
    expect(render('<p type="noindent">Flush</p>'))
      .to eq(["Flush", "字下げなし段落"])
  end

  it "uses くくり見出し and keeps the full text of a floating title" do
    xml = <<~XML
      <p type="floating-title"><semx element="floating-title">Group <span><strong>A</strong></span> title</semx></p>
    XML
    expect(render(xml)).to eq(["Group A title", "くくり見出し"])
  end
end
