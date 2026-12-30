# frozen_string_literal: true

require "spec_helper"
require "tmpdir"
require_relative "../../../support/docx_structure"

# The golden comparisons span multiple renderers.
# rubocop:disable-next RSpec/SpecFilePathFormat
RSpec.describe Metanorma::Jis::Docx::Adapter, "#convert" do
  attr_reader :actual, :modified, :sample, :reference

  # Share read-only snapshots so Uniword only renders and loads each file once.
  # rubocop:disable-next RSpec/BeforeAfterAll
  before(:context) do
    @actual = render_fixture("jis_sample")
    @modified = render_fixture("jis_modified")
    @sample = golden_structure("jis_sample")
    @reference = golden_structure("jis-z-5999")
  end

  def render_fixture(name)
    Dir.mktmpdir("jis-golden") do |directory|
      output = File.join(directory, "#{name}.docx")
      input = File.expand_path("../../../fixtures/#{name}.xml", __dir__)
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
      expect(template.style_names).to include(a_kind_of(String))
    end
  end

  it "matches cover styles" do
    expected = template_structure("JDT_表紙_JIS").style_names
    pending "c3: implement cover"
    expect(actual.style_names).to include(*expected)
  end

  # Ignore automatic numbering before titles. Check the template matches
  # before marking the renderer pending so missing reference text fails.
  def reference_styles(source, *patterns)
    styles = source.paragraph_styles(*patterns)
    expect(styles.values).to all(contain_exactly(a_kind_of(String)))
    styles
  end

  it "matches the commentary clause heading style" do
    expected = reference_styles(template_structure("JDT_解説"), /制定の趣旨\z/)
    pending "c7: implement commentary"
    expect(modified.paragraph_styles(*expected.keys)).to eq(expected)
  end

  it "matches both kana and Latin index heading styles" do
    expected = reference_styles(template_structure("JDT_索引"),
                                /用語索引（五十音順）\z/, /用語索引（アルファベット順）\z/)
    pending "c8: implement index"
    expect(modified.paragraph_styles(*expected.keys)).to eq(expected)
  end

  it "matches the MOD body variant's comparison annex and table styles" do
    expected = reference_styles(template_structure("JDT_本文_MOD"),
                                /JISと対応国際規格との対比表\z/, /\AJIS番号\z/)
    pending "c10: implement body variants"
    expect(modified.paragraph_styles(*expected.keys)).to eq(expected)
  end

  it "matches preface styles" do
    expected = reference_styles(reference, /\Aまえがき\z/,
                                /\Aこの規格は，産業標準化法に基づき/)
    rendered = actual.paragraph_styles(/\Aまえがき\z/, /\Aこの規格は，JIS X 0000/)
    pending "c4: implement preface"
    expect(rendered.values).to eq(expected.values)
  end

  it "matches the scope heading and its body paragraph" do
    expected = reference_styles(sample, /\A１適用範囲\z/, /\Aこの規格は，METANORMAで/)
    rendered = actual.paragraph_styles(/Scope\z/,
                                       /\AThis is a JIS sample document\.\z/)
    pending "c5: implement body styles"
    expect(rendered.values).to eq(expected.values)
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

  it "matches page setup, literal header and footer text and field types" do
    check_reference_sections
    pending "c6: implement sections"
    expect(actual).to have_attributes(sections: sample.sections,
                                      header_layouts: sample.header_layouts,
                                      footer_layouts: sample.footer_layouts)
  end
end
