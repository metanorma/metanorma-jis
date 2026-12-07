require "tmpdir"
require "uniword"
require_relative "../../../scripts/import_jdt2026_templates"

RSpec.describe Jdt2026Templates do
  it "converts a Word template while preserving its document parts" do
    # Use the existing JDT2023 body to exercise conversion independently
    # of the maintainer's JDT2026 source set.
    source = Dir[File.expand_path(
      "../../../reference-docs/JDT2023/**/JDT_本文.dotx", __dir__
    )].fetch(0)
    original = File.binread(source)

    Dir.mktmpdir do |dir|
      described_class.import("body", source, output_dir: dir)
      golden = File.join(dir, "body.docx")
      expect(Uniword.load(golden)).not_to be_nil
      Zip::File.open(source) do |template|
        Zip::File.open(golden) do |document|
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
