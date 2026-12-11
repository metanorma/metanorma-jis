require "tmpdir"
require "nokogiri"
require "uniword"
require_relative "../../../scripts/import_jdt2026_templates"

RSpec.describe Jdt2026Templates do
  described_class::KEYS.each do |key|
    it "loads the #{key} golden with its source sections, headers and footers" do
      source = File.join(described_class::SOURCE_DIR, described_class::SOURCES.fetch(key))
      golden = File.join(described_class::OUTPUT_DIR, "#{key}.docx")
      loaded = Uniword.load(golden)
      expect(loaded.body.section_properties).not_to be_nil

      Zip::File.open(source) do |template|
        Zip::File.open(golden) do |document|
          %w[header footer].each do |kind|
            count = template.entries.count { |entry| entry.name.match?(%r{\Aword/#{kind}\d+\.xml\z}) }
            expect(loaded.public_send("#{kind}s").size).to eq(count)
          end
          source_xml = Nokogiri::XML(template.read("word/document.xml"))
          golden_xml = Nokogiri::XML(document.read("word/document.xml"))
          sections = "//w:sectPr"
          expect(golden_xml.xpath(sections).size).to be >= 1
          expect(golden_xml.xpath(sections).map(&:to_xml)).to eq(source_xml.xpath(sections).map(&:to_xml))
          expect(document.entries.map(&:name)).to match_array(template.entries.map(&:name))
          template.entries.reject { |entry| entry.directory? || entry.name == described_class::CONTENT_TYPES }.each do |entry|
            expect(document.read(entry.name)).to eq(template.read(entry.name))
          end
          expect(document.read(described_class::CONTENT_TYPES)).to eq(
            template.read(described_class::CONTENT_TYPES).sub(described_class::TEMPLATE_TYPE, described_class::DOCUMENT_TYPE),
          )
        end
      end
    end
  end

  it "converts a Word template while preserving its document parts" do
    source = File.join(described_class::SOURCE_DIR, described_class::SOURCES.fetch("body"))
    original = File.binread(source)

    Dir.mktmpdir do |dir|
      described_class.import("body", source, output_dir: dir)
      # Read the golden once and check it from memory: Windows cannot
      # remove the temp dir while anything still holds the file open
      golden = File.binread(File.join(dir, "body.docx"))
      expect(Uniword.load(golden)).not_to be_nil
      Zip::File.open(source) do |template|
        Zip::File.open_buffer(golden) do |document|
          manifest = described_class::CONTENT_TYPES
          expect(document.read(manifest)).to include(described_class::DOCUMENT_TYPE)
          expect(document.entries.map(&:name)).to match_array(template.entries.map(&:name))
          template.entries.reject { |entry| entry.directory? || entry.name == manifest }.each do |entry|
            expect(document.read(entry.name)).to eq(template.read(entry.name))
          end
        end
      end
    end

    expect(File.binread(source)).to eq(original)
  end
end
