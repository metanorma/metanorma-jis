# frozen_string_literal: true

require "spec_helper"
require "metanorma/jis"
require "nokogiri"
require "tmpdir"
require "zip"

RSpec.describe "JDT2026 DOCX assembly", type: :feature do
  let(:adapter) { Metanorma::Jis::Docx::Adapter.new }

  def layout(name)
    File.expand_path("../../../../data/jis/jdt2026/#{name}.docx", __dir__)
  end

  def convert(fixture)
    source = File.expand_path("../../../fixtures/#{fixture}.xml", __dir__)
    Dir.mktmpdir do |directory|
      output = File.join(directory, "assembled.docx")
      adapter.convert(source, output)
      read_sections(output)
    end
  end

  # Resolve each section's own references. Different packages use the same
  # relationship IDs for unrelated parts, including different default headers.
  def read_sections(path)
    Zip::File.open(path) do |zip|
      body = Nokogiri::XML(zip.read("word/document.xml")).at_xpath("//w:body")
      targets = relationship_targets(zip)
      body.element_children.slice_after do |node|
        node.at_xpath("w:pPr/w:sectPr")
      end.map { |nodes| read_section(nodes, targets, zip) }
    end
  end

  def relationship_targets(zip)
    rels = Nokogiri::XML(zip.read("word/_rels/document.xml.rels"))
    rels.root.element_children.to_h { |r| [r["Id"], r["Target"]] }
  end

  def read_section(nodes, targets, zip)
    last = nodes.last
    section = last.at_xpath("w:pPr/w:sectPr") || last
    {
      content: nodes.map { |node| node.xpath(".//w:t").text }.join,
      numbering: numbering(section),
      setup: page_setup(section),
      parts: running_text(section, targets, zip),
    }
  end

  def numbering(section)
    page = section.at_xpath("w:pgNumType")
    [page&.[]("w:fmt"), page&.[]("w:start")]
  end

  def page_setup(section)
    section.xpath("w:pgSz | w:pgMar | w:type | w:titlePg").to_h do |el|
      [el.name, el.attributes.transform_values(&:value)]
    end
  end

  def running_text(section, targets, zip)
    section.xpath("w:headerReference | w:footerReference").to_h do |ref|
      target = targets.fetch(ref["r:id"])
      xml = Nokogiri::XML(zip.read("word/#{target}"))
      [[ref.name, ref["w:type"]], xml.xpath("//w:t").map(&:text).join]
    end
  end

  def expected_sections(cover, body, *companions)
    [read_sections(layout(cover)).first, *read_sections(layout(body)),
     *companions.map { |name| read_sections(layout(name)).first }]
  end

  def layouts(sections)
    sections.map { |section| section.slice(:setup, :parts) }
  end

  def jis_content
    [
      /X 0003:2026/, /まえがき.*試験方法の概要/, /圧力の測定.*測定結果/,
      /解説.*制定の趣旨/, /索引.*あつりょく.*Pressure/
    ]
  end

  def jis_numbering
    [[nil, nil], ["lowerLetter", nil], ["decimal", nil],
     %w[decimal 1], [nil, nil]]
  end

  it "keeps the JIS cover, front matter, body, commentary and index in order",
     :aggregate_failures do
    actual = convert("jis_assembly")
    expected = expected_sections("cover-jis", "body", "commentary", "index")
    expect(layouts(actual)).to eq(layouts(expected))
    expect(actual.map { |s| s[:numbering] }).to eq(jis_numbering)
    expect(actual.map { |s| s[:content] }).to match(jis_content)
  end

  def amendment_content
    [/\(MOD\)/, /追補の概要/, /追補1の序文.*改正後の本文/]
  end

  it "uses the international 追補 body for MOD with no companions",
     :aggregate_failures do
    actual = convert("jis_amendment_mod")
    expected = expected_sections("cover-amd", "body-amd-intl")
    expect(adapter.template_path).to eq(layout("body-amd-intl"))
    expect(layouts(actual)).to eq(layouts(expected))
    expect(actual.map { |s| s[:content] }).to match(amendment_content)
  end
end
