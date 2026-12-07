# frozen_string_literal: true

require "spec_helper"
require "isodoc/jis"
require "zip"
require "nokogiri"

# This spec covers mapping data and uses the style_mapping_spec.rb filename.
# rubocop:disable-next RSpec/SpecFilePathFormat
RSpec.describe IsoDoc::Jis::Docx::StyleResolver do
  let(:resolver) { described_class.new }
  let(:styles) do
    path = File.expand_path("../../../../#{template}", __dir__)
    Zip::File.open(path) do |zip|
      Nokogiri::XML(zip.read("word/styles.xml"))
    end
  end

  [
    "reference-docs/JDT2023/ﾚｲｱｳﾄ/JDT_追補_国際規格指示無し_本文.dotx",
    "data/jis/template.docx",
  ].each do |template_path|
    context "with #{template_path}" do
      let(:template) { template_path }

      it "resolves amendment_preamble to the 序文 paragraph style" do
        id = styles.at_xpath(
          "//w:style[@w:type='paragraph'][w:name/@w:val='序文']/@w:styleId",
        )
        expect(resolver.paragraph_style(:amendment_preamble)).to eq(id&.value)
      end

      it "resolves ruled_paragraph to the underlined 罫線段落 style" do
        id = styles.at_xpath(
          "//w:style[@w:type='paragraph'][w:name/@w:val='罫線段落']" \
          "[w:rPr/w:u/@w:val='single']/@w:styleId",
        )
        expect(resolver.paragraph_style(:ruled_paragraph)).to eq(id&.value)
      end
    end
  end
end
