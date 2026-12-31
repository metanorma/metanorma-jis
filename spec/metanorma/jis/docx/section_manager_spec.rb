# frozen_string_literal: true

require "spec_helper"
require "metanorma/jis/docx/section_manager"
require "nokogiri"
require "uniword"

RSpec.describe Metanorma::Jis::Docx::SectionManager do
  let(:root) do
    Uniword.load(File.expand_path("../../../../data/jis/template.docx",
                                  __dir__))
  end
  let(:doc) { Uniword::Builder::DocumentBuilder.new(root, allocator: root.allocator) }
  let(:template) { Nokogiri::XML(root.body.section_properties.to_xml).root }
  let(:namespaces) do
    { "w" => "http://schemas.openxmlformats.org/wordprocessingml/2006/main" }
  end

  def manager
    @manager ||= described_class.new(doc)
  end

  def last_section
    root.body.paragraphs.last.properties.section_properties
  end

  def retained_settings(node)
    node.xpath("w:headerReference | w:footerReference | w:titlePg | " \
               "w:cols | w:docGrid", namespaces)
      .group_by(&:name).transform_values { |nodes| nodes.map(&:to_xml) }
  end

  it "appends a landscape break through the JIS DOCX section manager" do
    expect { manager.insert_section_break(:landscape) }
      .to change { root.body.paragraphs.size }.by(1)
  end

  { portrait: %w[11906 16838],
    landscape: %w[16838 11906] }.each do |orientation, dimensions|
    context "with a #{orientation} break" do
      let(:section) do
        manager.insert_section_break(orientation)
        xml = Nokogiri::XML(root.body.paragraphs.last.to_xml)
        xml.at_xpath("/w:p/w:pPr/w:sectPr", namespaces)
      end

      it "nests the oriented A4 size inside paragraph properties" do
        size = section.at_xpath("w:pgSz", namespaces)
        expect([size["w:orient"], size["w:w"], size["w:h"]]).to eq(
          [orientation.to_s, *dimensions],
        )
      end

      it "copies the template's running heads, title page, columns and grid",
         :aggregate_failures do
        expected = retained_settings(template)
        names = %w[headerReference footerReference titlePg cols docGrid]
        expect(expected.keys).to match_array(names)
        expect(retained_settings(section)).to eq(expected)
      end

      it "keeps numbering continuous", :aggregate_failures do
        start = "w:pgNumType/@w:start"
        expect(section.xpath(start, namespaces)).to be_empty
        expect(template.at_xpath(start, namespaces).value).to eq("1")
      end
    end
  end

  it "uses the JDT A4 landscape blank's margins" do
    manager.insert_section_break(:landscape)
    margins = last_section.page_margins
    sides = %i[top bottom left right header footer gutter]
    values = sides.map { |name| margins.public_send(name) }
    expect(values).to eq([1247, 1247, 1588, 1644, 0, 0, 0])
  end

  def margins_of(section)
    %i[top bottom left right header footer gutter]
      .map { |name| section.page_margins.public_send(name) }
  end

  it "uses the JDT A4 portrait margins of the template's final section",
     :aggregate_failures do
    manager.insert_section_break(:portrait)
    jdt = [1644, 1588, 1247, 1247, 907, 1134, 0]
    expect(margins_of(last_section)).to eq(jdt)
    expect(margins_of(root.body.section_properties)).to eq(jdt)
  end

  def insert_both_breaks
    %i[landscape portrait].map do |orientation|
      manager.insert_section_break(orientation)
      last_section
    end
  end

  it "keeps successive sections independent of each other and the template",
     :aggregate_failures do
    first, second = insert_both_breaks
    first.header_references.clear
    expect(second.header_references.size).to eq(3)
    expect(root.body.section_properties.header_references.size).to eq(3)
    expect(first.page_size.orientation).to eq("landscape")
  end

  it "supports a document without template section properties",
     :aggregate_failures do
    root.body.section_properties = nil
    manager.insert_section_break(:portrait)
    expect(last_section.header_references).to be_empty
    expect(last_section.page_numbering).to be_nil
  end

  it "appends one unnumbered cover break for direct callers",
     :aggregate_failures do
    expect { manager.insert_section_break(:cover) }
      .to change { root.body.paragraphs.size }.by(1)
    section = Nokogiri::XML(last_section.to_xml).root
    fields = "w:headerReference | w:footerReference | w:pgNumType"
    expect(section.xpath(fields, namespaces)).to be_empty
  end

  it "preserves the direct cover break's portrait A4 setup",
     :aggregate_failures do
    manager.insert_section_break(:cover)
    size = { orientation: "portrait", width: 11_906, height: 16_838 }
    expect(last_section.page_size).to have_attributes(size)
    expect(margins_of(last_section).first(6))
      .to eq([1797, 1797, 1440, 1440, 851, 992])
  end

  it "leaves the template section intact after a cover break" do
    original = root.body.section_properties.to_xml
    manager.insert_section_break(:cover)
    expect(root.body.section_properties.to_xml).to eq(original)
  end

  def preface_template
    paragraph = root.body.paragraphs.find do |p|
      p.properties&.section_properties
    end
    Nokogiri::XML(paragraph.properties.section_properties.to_xml).root
  end

  def check_numbering(section)
    numbers = section.at_xpath("w:pgNumType", namespaces)
    expect([numbers["w:fmt"], numbers["w:start"]]).to eq(%w[decimal 1])
  end

  def rotate_body
    cover = Metanorma::Jis::Docx::Model::Cover.new
    sections = described_class.new(doc, cover: cover)
    Uniword::Builder::DocumentBuilder.clear_body_content(root.body)
    sections.start(:body)
    sections.page_break("landscape")
    sections.finish
    root.body.section_properties
  end

  it "restarts only once when the body after a cover changes orientation",
     :aggregate_failures do
    wide = rotate_body
    expect(last_section.type.value).to eq("oddPage")
    expect(last_section.page_numbering.start).to eq(1)
    expect(wide.page_size.orientation).to eq("landscape")
    expect(wide.page_numbering).to be_nil
  end

  %i[front_matter body].each do |layout|
    it "uses the template's #{layout} heads and restarts decimal numbering",
       :aggregate_failures do
      expected = layout == :body ? template : preface_template
      manager.insert_section_break(layout)
      section = Nokogiri::XML(last_section.to_xml).root
      expect(retained_settings(section)).to eq(retained_settings(expected))
      check_numbering(section)
    end
  end

  def check_references(section)
    types = %w[even default first]
    expect(section.header_references.map(&:type)).to eq(types)
    expect(section.footer_references.map(&:type)).to eq(types)
  end

  def check_grid(section, layout)
    pitch = layout == :index ? 261 : 340
    expect(section.doc_grid.line_pitch).to eq(pitch)
    expect(section.columns.space).to eq(425)
  end

  %i[commentary index].each do |layout|
    it "uses the #{layout} running heads and restarts decimal numbering",
       :aggregate_failures do
      manager.insert_section_break(layout)
      expect(last_section.title_pg).to be_a(Uniword::Wordprocessingml::TitlePg)
      check_references(last_section)
      check_numbering(Nokogiri::XML(last_section.to_xml).root)
      check_grid(last_section, layout)
    end
  end

  {
    front_matter: [11_907, 16_840], body: [11_907, 16_840],
    commentary: [11_906, 16_838], index: [11_906, 16_838]
  }.each do |layout, dimensions|
    it "preserves the JDT2019 #{layout} page setup", :aggregate_failures do
      manager.insert_section_break(layout)
      size = last_section.page_size
      expect([size.width, size.height]).to eq(dimensions)
      expect(margins_of(last_section))
        .to eq([1644, 1588, 1247, 1247, 907, 1134, 0])
    end
  end
end
