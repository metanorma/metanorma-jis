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

  def rendered_paragraph(xml)
    node = Metanorma::Document::Components::Paragraphs::ParagraphBlock.from_xml(xml)
    renderer.render(node)
    doc.model.body.paragraphs.last
  end

  def rendered_style(xml)
    rendered_paragraph(xml).style
  end

  it "uses 字下げなし段落 for Standoc's noindent role" do
    expect(rendered_style('<p type="noindent">Text</p>'))
      .to eq(resolver.paragraph_style(:body_text_noindent))
  end

  it "uses くくり見出し for a group heading" do
    expect(rendered_style('<p type="group-heading">Title</p>'))
      .to eq(resolver.paragraph_style(:group_heading))
  end

  it "uses レイアウト調整用 for a layout spacer" do
    expect(rendered_style('<p class="spacer"/>'))
      .to eq(resolver.paragraph_style(:layout_spacer))
  end

  it "keeps a protected layout spacer between body paragraphs" do
    rendered_paragraph("<p>Before</p>")
    rendered_paragraph('<p type="layout-spacer"/>')
    rendered_paragraph("<p>After</p>")

    expect(doc.model.body.paragraphs.map(&:text))
      .to eq(["Before", "\u00A0", "After"])
  end

  it "leaves an ordinary empty body paragraph empty" do
    expect(rendered_paragraph("<p/>")).to have_attributes(
      style: eq(resolver.paragraph_style(:body_text)), runs: be_empty,
    )
  end

  it "keeps author text in a paragraph with the spacer class" do
    paragraph = rendered_paragraph('<p class="spacer">Real text</p>')
    expect(paragraph.text).to eq("Real text")
  end

  it "keeps inline-only content and its formatting in a layout spacer" do
    xml = '<p type="layout-spacer"><strong>Title</strong></p>'
    runs = rendered_paragraph(xml).runs
    expect(runs.map { |run| [run.text_string, run.properties&.bold&.value] })
      .to eq([["Title", true]])
  end

  it "preserves a point bookmark in a spacer" do
    xml = '<p type="spacer"><bookmark id="target"/></p>'
    paragraph = rendered_paragraph(xml)
    expect(paragraph.bookmark_starts.map(&:name)).to eq(["target"])
  end

  it "protects a whitespace-only spacer" do
    expect(rendered_paragraph('<p type="spacer">　 </p>').text).to eq("\u00A0")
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
