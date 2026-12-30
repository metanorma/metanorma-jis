# frozen_string_literal: true

require "spec_helper"
require "metanorma/jis"
require "nokogiri"
require "uniword"

# The JIS DOCX renderer lives under Metanorma::Jis.
# rubocop:disable-next RSpec/SpecFilePathFormat
RSpec.describe Metanorma::Jis::Docx::InlineRenderer do
  let(:resolver) { Metanorma::Jis::Docx::StyleResolver.new }
  let(:paragraph) do
    Metanorma::Document::Components::Paragraphs::ParagraphBlock.from_xml(
      "<p><strong>強調文字</strong> and <strong>JIS Z 8301</strong></p>",
    )
  end

  let(:renderer) do
    Metanorma::Jis::Docx::Renderers::ParagraphRenderer.new(
      doc: Uniword::Builder::DocumentBuilder.new, resolver: resolver,
    )
  end

  let(:xml) { Nokogiri::XML(renderer.render(paragraph).model.to_xml) }

  it "uses 強調 on both strong runs without direct bold", :aggregate_failures do
    expect(xml.xpath("//w:r/w:t").map(&:text))
      .to eq(["強調文字", " and ", "JIS Z 8301"])
    expect(xml.xpath("//w:r[w:rPr/w:rStyle/@w:val='afffff6']/w:t").map(&:text))
      .to eq(["強調文字", "JIS Z 8301"])
    expect(xml.xpath("//w:rPr/w:b")).to be_empty
  end

  it "uses the JDT2026 body's character style IDs", :aggregate_failures do
    path = Metanorma::Jis::Docx::StyleMapping.template_path(:body)
    bound = resolver.for_template(Uniword.load(path))
    expect(bound.lookup(:emphasis)).to eq("afffff2")
    expect(bound.lookup(:standard_number)).to eq("afffd")
  end

  context "with nested character styles" do
    let(:paragraph) do
      Metanorma::Document::Components::Paragraphs::ParagraphBlock.from_xml(
        <<~XML.delete("\n"),
          <p><strong><tt>強調文字</tt></strong>と
          <strong><link target="a">JIS</link></strong>
          <tt>code <strong>Z</strong></tt>
          <link target="b">link <strong>8301</strong></link></p>
        XML
      )
    end

    it "keeps 強調 in either nesting order and limits it to strong text" do
      styled = xml.xpath("//w:r[w:rPr/w:rStyle/@w:val='afffff6']/w:t")
      expect(styled.map(&:text)).to eq(["強調文字", "JIS", "Z", "8301"])
    end

    it "keeps the surrounding code and link styles" do
      styles = xml.xpath("//w:r[w:t='code ' or w:t='link ']/w:rPr/w:rStyle")
      expect(styles.map { |style| style["w:val"] })
        .to eq([resolver.lookup(:inline_code), resolver.lookup(:hyperlink)])
    end

    it "keeps bold alongside code and link styles when 強調 is unmapped" do
      resolver.mapping.fetch("character_styles").delete("emphasis")
      styles = xml.xpath("//w:r[w:rPr/w:b]/w:rPr/w:rStyle/@w:val")
      expect(styles.map(&:value))
        .to eq([resolver.lookup(:inline_code), resolver.lookup(:hyperlink)] * 2)
    end
  end

  it "falls back to direct bold when emphasis is unmapped" do
    resolver.mapping.fetch("character_styles").delete("emphasis")
    para = Uniword::Builder::ParagraphBuilder.new
    described_class.new(resolver).render(paragraph, para)
    result = Nokogiri::XML(para.model.to_xml)
    expect(result.xpath("//w:r/w:rPr/w:b").size).to eq(2)
  end
end
