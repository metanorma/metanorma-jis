# frozen_string_literal: true

require "spec_helper"
require "metanorma/jis"
require "zip"
require "nokogiri"

# The filename follows the mapping data this spec verifies.
# rubocop:disable-next RSpec/SpecFilePathFormat
RSpec.describe Metanorma::Jis::Docx::StyleResolver do
  let(:resolver) { described_class.new }
  let(:template) { Metanorma::Jis::Docx::StyleMapping.template_path }
  let(:styles) do
    Nokogiri::XML(read_part(template, "word/styles.xml"))
  end

  let(:source_path) { "reference-docs/JDT2019/ﾚｲｱｳﾄ/JDT_本文.dotx" }
  let(:source) { File.expand_path("../../../../#{source_path}", __dir__) }

  def read_part(path, part)
    Zip::File.open(path) { |archive| archive.read(part) }
  end

  it "documents the body template source and rebuild command" do
    readme = File.read(File.expand_path("../../../../README.adoc", __dir__))
    instructions = readme[/^=== Template source$.*?(?=^== )/m]
    command = "bundle exec ruby scripts/import_jdt2019_template.rb"
    expect(instructions).to include(source_path, command)
  end

  # styles.xml includes w:docDefaults. The adapter clears the sample body.
  %w[word/styles.xml word/numbering.xml word/document.xml].each do |part|
    it "preserves #{part} from the JDT2019 body template" do
      expect(read_part(template, part)).to eq(read_part(source, part))
    end
  end

  it "declares a Word document in the package manifest" do
    expect(read_part(template, "[Content_Types].xml"))
      .to include("wordprocessingml.document.main+xml")
  end

  %w[paragraph character].each do |type|
    it "maps every #{type} key to an ID of that type in the body template" do
      ids = styles.xpath("//w:style[@w:type='#{type}']/@w:styleId").map(&:value)
      expect(ids).to include(*resolver.mapping.fetch("#{type}_styles").values)
    end
  end

  it "identifies paragraphs numbered by the template" do
    ids = styles.xpath("//w:style[@w:type='paragraph']" \
                       "[w:pPr/w:numPr/w:numId/@w:val > 0]/@w:styleId")
    expect(resolver.mapping.fetch("auto_numbered_styles"))
      .to match_array(ids.map(&:value))
  end

  [
    "reference-docs/JDT2023/ﾚｲｱｳﾄ/JDT_追補_国際規格指示無し_本文.dotx",
    "data/jis/template.docx",
  ].each do |template_path|
    context "with #{template_path}" do
      let(:template) do
        File.expand_path("../../../../#{template_path}", __dir__)
      end

      it "resolves amendment_preamble to the 序文 paragraph style" do
        id = styles.at_xpath(
          "//w:style[@w:type='paragraph'][w:name/@w:val='序文']/@w:styleId",
        )
        expect(resolver.paragraph_style(:amendment_preamble)).to eq(id.value)
      end

      it "resolves ruled_paragraph to the underlined 罫線段落 style" do
        id = styles.at_xpath(
          "//w:style[@w:type='paragraph'][w:name/@w:val='罫線段落']" \
          "[w:rPr/w:u/@w:val='single']/@w:styleId",
        )
        expect(resolver.paragraph_style(:ruled_paragraph)).to eq(id.value)
      end
    end
  end
end
