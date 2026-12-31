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

  def convert(fixture, append: nil)
    source = File.expand_path("../../../fixtures/#{fixture}.xml", __dir__)
    if append
      xml = File.read(source)
      source = xml.sub("</jis-standard>", "#{append}</jis-standard>")
    end
    render(source)
  end

  def render(source)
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
    [*cover_faces(cover), *read_sections(layout(body)),
     *companions.map { |name| read_sections(layout(name)).first }]
  end

  # The template's last face continues page 3 after a manual page break. The
  # rendered cover starts that face with its section break instead.
  def cover_faces(name)
    faces = read_sections(layout(name))
    expect(faces.size).to eq(4)
    faces.last[:setup].delete("type")
    faces
  end

  def layouts(sections)
    sections.map { |section| section.slice(:setup, :parts) }
  end

  def jis_content
    [
      /X 0003:2026/, *inner_and_back_cover,
      /まえがき.*試験方法の概要/, /圧力の測定.*測定結果/,
      /解説.*制定の趣旨/, /索引.*あつりょく.*Pressure/
    ]
  end

  def inner_and_back_cover
    [/産業標準化法の規定/, /発　行　所/, /\AJAPANESE INDUSTRIAL STANDARD/]
  end

  def jis_numbering
    [*[[nil, nil]] * 4, ["lowerLetter", nil], ["decimal", nil],
     %w[decimal 1], [nil, nil]]
  end

  def presented_standard
    path = File.expand_path("../../../fixtures/jis_presentation_parts.adoc",
                            __dir__)
    xml = Dir.mktmpdir do |dir|
      Dir.chdir(dir) { Asciidoctor.convert(File.read(path), *OPTIONS) }
    end
    IsoDoc::Jis::PresentationXMLConvert.new(presxml_options)
      .convert("test", xml, true)
  end

  def presented_content
    [
      /Foreword text/,
      /序　文.*Introductory text.*Scope text.*Annex text/m,
      /解　説.*Commentary text.*Commentary detail/m,
      /索引.*Pressure.*Measurement.*箇条/m,
    ]
  end

  def expect_presented_content(actual)
    content = actual.drop(4).map { |s| s[:content] }
    expect(content).to match(presented_content)
    expect(content[1]).not_to include("Commentary text.")
  end

  it "routes the presentation converter's introduction, commentary and index",
     :aggregate_failures do
    actual = render(presented_standard)
    expected = expected_sections("cover-jis", "body", "commentary", "index")
    expect(layouts(actual)).to eq(layouts(expected))
    expect(actual.map { |s| s[:numbering] }).to eq(jis_numbering)
    expect_presented_content(actual)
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
    [/\(MOD\)/, *inner_and_back_cover, /追補の概要/,
     /追補1の序文.*改正後の本文/]
  end

  it "ends at the body when the standard has no companions" do
    actual = convert("jis_sample")
    expected = expected_sections("cover-jis", "body")
    expect(layouts(actual)).to eq(layouts(expected))
  end

  it "appends the index directly after the body when commentary is absent" do
    index = "<index><latin-index>Pressure</latin-index></index>"
    actual = convert("jis_sample", append: index)
    expected = expected_sections("cover-jis", "body", "index")
    expect(layouts(actual)).to eq(layouts(expected))
  end

  def standard_index
    <<~XML
      <indexsect><title>索引</title>
        <ol><li><p>Pressure</p><ul><li>Measurement</li></ul></li></ol>
      </indexsect>
    XML
  end

  it "keeps the entries of an indexsect without commentary",
     :aggregate_failures do
    actual = convert("jis_sample", append: standard_index)
    expected = expected_sections("cover-jis", "body", "index")
    expect(layouts(actual)).to eq(layouts(expected))
    expect(actual.last[:content]).to eq("索引1. Pressure・ Measurement")
  end

  def wide_commentary
    <<~XML
      <commentary><clause>
        <p>Opening</p>
        <pagebreak orientation="landscape"/><p>Wide</p>
        <pagebreak orientation="portrait"/><p>Continuation</p>
      </clause></commentary>
    XML
  end

  def commentary_settings(section)
    setup = section.fetch(:setup)
    [setup.fetch("pgSz")["orient"], setup.key?("titlePg"), *section[:numbering]]
  end

  def expected_commentary_settings
    [
      ["portrait", true, "decimal", "1"],
      ["landscape", false, "decimal", nil],
      ["portrait", false, "decimal", nil],
    ]
  end

  it "applies commentary first-page settings and restart only at its opening",
     :aggregate_failures do
    parts = convert("jis_sample", append: wide_commentary).drop(6)
    expected = read_sections(layout("commentary")).first.fetch(:parts)
    expect(parts.map { |s| s[:parts] }).to eq([expected] * 3)
    expect(parts.map { |s| commentary_settings(s) })
      .to eq(expected_commentary_settings)
  end

  it "uses the international 追補 body for MOD with no companions",
     :aggregate_failures do
    actual = convert("jis_amendment_mod")
    expected = expected_sections("cover-amd", "body-amd")
    expect(adapter.template_path).to eq(layout("body-amd"))
    expect(layouts(actual)).to eq(layouts(expected))
    expect(actual.map { |s| s[:content] }).to match(amendment_content)
  end
end
