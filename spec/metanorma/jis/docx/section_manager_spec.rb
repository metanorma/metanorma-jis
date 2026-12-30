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

  { portrait: %w[11907 16840],
    landscape: %w[16840 11907] }.each do |orientation, dimensions|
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

  def cover_template
    path = Metanorma::Jis::Docx::StyleMapping.template_path(:"cover-jis")
    Uniword.load(path)
  end

  it "keeps the cover template's copyright footers and no page numbering",
     :aggregate_failures do
    manager.start_part(:cover, cover_template)
    manager.start_part(:front_matter)
    expect(last_section.header_references).to be_empty
    expect(last_section.footer_references.map(&:type)).to eq(%w[default first])
    expect(last_section.page_numbering).to be_nil
  end

  it "leaves the template's running heads intact after a cover break",
     :aggregate_failures do
    manager.insert_section_break(:cover)
    expect(root.body.section_properties.header_references.size).to eq(3)
    expect(root.body.section_properties.footer_references.size).to eq(3)
  end

  { front_matter: ["lowerLetter", nil], body: ["decimal", nil],
    commentary: ["decimal", "1"] }.each do |layout, numbering|
    it "preserves #{layout} numbering and running heads",
       :aggregate_failures do
      manager.insert_section_break(layout)
      section = Nokogiri::XML(last_section.to_xml).root
      expect(retained_settings(section)).to eq(retained_settings(template))
      page_numbers = section.at_xpath("w:pgNumType", namespaces)
      expect([page_numbers["w:fmt"], page_numbers["w:start"]]).to eq(numbering)
    end
  end

  %i[cover front_matter body commentary index].each do |layout|
    it "preserves the #{layout} page setup", :aggregate_failures do
      manager.insert_section_break(layout)
      source = root.body.section_properties
      expect(last_section.page_size.to_xml).to eq(source.page_size.to_xml)
      expect(margins_of(last_section)).to eq(margins_of(source))
    end
  end
end
