# frozen_string_literal: true

require "spec_helper"
require "tmpdir"
require_relative "../../../support/docx_structure"

# The golden comparisons span multiple renderers.
# rubocop:disable-next RSpec/SpecFilePathFormat
RSpec.describe Metanorma::Jis::Docx::Adapter, "#convert" do
  attr_reader :actual, :sample, :reference

  # Share read-only snapshots so Uniword only renders and loads each file once.
  # rubocop:disable-next RSpec/BeforeAfterAll
  before(:context) do
    @actual = render_sample
    @sample = golden_structure("jis_sample")
    @reference = golden_structure("jis-z-5999")
  end

  def render_sample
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
    DocxStructure.new(File.join(directory, "#{name}.dotx")).tap do |template|
      expect(template.style_ids).to include(a_kind_of(String))
    end
  end

  {
    "c3" => ["cover", "JDT_表紙_JIS"],
    "c7" => ["commentary", "JDT_解説"],
    "c8" => ["index", "JDT_索引"],
    "c10" => ["body variants", "JDT_本文_MOD"],
  }.each do |card, (feature, template)|
    it "matches #{feature} styles" do
      expected = template_structure(template).style_ids
      pending "#{card}: implement #{feature}"
      expect(actual.style_ids).to include(*expected)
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
    pending "c5: implement body styles"
    expect(actual.style_ids).to include(*sample.style_ids)
  end

  # Extraction regressions must fail before the renderer comparison is pending.
  # In particular, the page fields in these footers are inside structured tags.
  def check_reference_sections
    expect(template_structure("JDT_本文")).to have_attributes(
      style_ids: include("IDT", "a7"),
      sections: [sample.sections.fetch(0)] * 2,
    )
    expect(reference).to have_attributes(
      sections: have_attributes(size: 3),
      footers: include("2\n", "1\n解　2"),
    )
  end

  it "matches the sample page setup and header and footer text" do
    check_reference_sections
    pending "c6: implement sections"
    expect(actual).to have_attributes(sections: sample.sections,
                                      headers: sample.headers,
                                      footers: sample.footers)
  end
end
