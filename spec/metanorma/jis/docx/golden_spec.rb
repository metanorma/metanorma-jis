# frozen_string_literal: true

require "spec_helper"
require "isodoc/jis"
require "tmpdir"
require_relative "../../../support/docx_structure"

# The card fixes this path for the shared golden comparisons.
# rubocop:disable RSpec/SpecFilePathFormat
RSpec.describe IsoDoc::Jis::Docx::Adapter, "#convert" do
  # rubocop:enable RSpec/SpecFilePathFormat
  let(:sample) { golden_structure("jis_sample") }
  let(:reference) { golden_structure("jis-z-5999") }
  let(:actual) do
    Dir.mktmpdir("jis-golden") do |directory|
      output = File.join(directory, "jis_sample.docx")
      input = File.expand_path("../../../fixtures/jis_sample.xml", __dir__)
      described_class.new.convert(File.read(input), output)
      DocxStructure.new(output)
    end
  end

  def golden_structure(name)
    directory = File.expand_path("../../../fixtures/golden", __dir__)
    DocxStructure.new(File.join(directory, "#{name}.docx"))
  end

  def template_structure(name)
    directory = File.expand_path(
      "../../../../reference-docs/JDT2019/ﾚｲｱｳﾄ", __dir__
    )
    DocxStructure.new(File.join(directory, "#{name}.dotx"))
  end

  {
    "c3" => ["cover", "JDT_表紙_JIS"],
    "c7" => ["commentary", "JDT_解説"],
    "c8" => ["index", "JDT_索引"],
    "c10" => ["body variants", "JDT_本文_MOD"],
  }.each do |card, (feature, template)|
    it "matches #{feature} styles" do
      expected = template_structure(template).style_ids
      matched = actual.style_ids & expected
      pending "#{card}: implement #{feature}"
      expect(matched).to eq(expected).and include(a_kind_of(String))
    end
  end

  it "matches preface styles" do
    # The golden's まえがき見出し and まえがき段落 style IDs.
    styles = %w[aff4 aff5]
    matched = actual.style_ids & reference.style_ids
    pending "c4: implement preface"
    expect(matched).to include(*styles)
  end

  it "matches body styles" do
    styles = actual.style_ids
    expected = sample.style_ids
    pending "c5: implement body styles"
    expect(styles).to include(*expected)
  end

  # The sample's single section already matches; c6 enables this together with
  # the comparisons for the remaining section layouts.
  it "matches section page setups", skip: "c6: implement sections" do
    expect(actual.sections).to eq(sample.sections)
  end

  # The helper regression must fail before only the renderer assertion is made
  # pending; aggregate_failures would defer it and hide extraction regressions.
  # rubocop:disable-next RSpec/MultipleExpectations
  it "matches header and footer text" do
    parts = [actual.headers, actual.footers]
    expected = [sample.headers, sample.footers]
    # These page field results live inside structured document tags.
    expect(reference.footers).to include("2\n", "1\n解　2")
    pending "c6: implement sections"
    expect(parts).to eq(expected)
  end
end
