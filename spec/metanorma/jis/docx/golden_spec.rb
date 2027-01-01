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
    input = File.expand_path("../../../fixtures/#{name}.xml", __dir__)
    render_xml(File.read(input))
  end

  def render_xml(xml)
    Dir.mktmpdir("jis-golden") do |directory|
      output = File.join(directory, "rendered.docx")
      described_class.new.convert(xml, output)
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

  let(:golden_styles) { sample.style_names | reference.style_names }

  let(:body_template) { template_structure("JDT_本文") }

  it "matches cover styles" do
    expected = template_structure("JDT_表紙_JIS").style_names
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
    expect(modified.paragraph_styles(*expected.keys)).to eq(expected)
  end

  it "omits the standalone title like JDT_索引", :aggregate_failures do
    title = /\A用語索引\z/
    template = template_structure("JDT_索引")
    expect(template.paragraph_styles(title).fetch(title)).to be_empty
    expect(modified.paragraph_styles(title).fetch(title)).to be_empty
  end

  it "matches the MOD body variant's comparison annex and table styles" do
    expected = reference_styles(template_structure("JDT_本文_MOD"),
                                /JISと対応国際規格との対比表\z/, /\AJIS番号\z/)
    expect(modified.paragraph_styles(*expected.keys)).to eq(expected)
  end

  it "matches preface styles" do
    expected = reference_styles(reference, /\Aまえがき\z/,
                                /\Aこの規格は，産業標準化法に基づき/)
    rendered = actual.paragraph_styles(/\Aまえがき\z/, /\Aこの規格は，JIS X 0000/)
    expect(rendered.values).to eq(expected.values)
  end

  it "matches the scope heading and its body paragraph" do
    expected = reference_styles(sample, /\A１適用範囲\z/, /\Aこの規格は，METANORMAで/)
    rendered = actual.paragraph_styles(/Scope\z/,
                                       /\AThis is a JIS sample document\.\z/)
    expect(rendered.values).to eq(expected.values)
  end

  def body_blocks
    <<~XML
      <p>Body</p><note><p>Note</p></note>
      <example><p>EXAMPLE</p></example>
      <table>
        <thead><tr><th>Head</th></tr></thead>
        <tbody><tr><td>Cell</td></tr></tbody>
      </table>
      <figure><fmt-name>Figure title</fmt-name></figure>
    XML
  end

  def nested_body
    clauses = 5.downto(1).reduce(body_blocks) do |text, level|
      "<clause><title>Level #{level}</title>#{text}</clause>"
    end
    render_xml(<<~XML)
      <jis-standard xmlns="https://www.metanorma.org/ns/jis" type="presentation">
        <sections>#{clauses}</sections>
        <annex><title>Annex</title><clause><title>A.1</title></clause></annex>
      </jis-standard>
    XML
  end

  def check_headings_and_text(body)
    headings = (1..5).map { |level| /\ALevel #{level}\z/ }
    styles = body.paragraph_styles(*headings, /\ABody\z/, /Note\z/)
    expect(styles.values).to eq(%w[序文 箇条２ 箇条３ 箇条４ 箇条５ 段落 注記１].zip)
  end

  def check_body_blocks(body)
    blocks = body.paragraph_styles(/\AHead\z/, /\ACell\z/, /\AFigure title\z/,
                                   /\AAnnex\z/, /\AA\.1\z/)
    expect(blocks.values).to eq(%w[表内＿段落（中央） 表内＿段落 図題 附属書見出し 箇条１].zip)
    example = reference_styles(reference, /\A例[[:space:]]+EXAMPLE\z/)
    expect(body.paragraph_styles(*example.keys)).to eq(example)
  end

  # Check the mappings even for roles the adapter does not yet emit, such
  # as terms and bibliography entries. IDs are local to each Word file.
  def mapped_body_styles(body)
    resolver = described_class.new.resolver
    keys = %i[body_text heading1 heading2 heading3 heading4 heading5
              note example table_title table_header table_body figure
              figure_title terms term_num term_definition annex annex_clause1
              bibliography biblio_entry]
    keys.map { |key| body.paragraph_style_name(resolver.paragraph_style(key)) }
  end

  it "body styleIds are a subset of the golden styleIds", :aggregate_failures do
    body = nested_body
    check_headings_and_text(body)
    check_body_blocks(body)
    expect(golden_styles).to include(*body.style_names)
    expect(golden_styles).to include(*mapped_body_styles(body))
  end

  # Check the reference documents as well as the rendered output.
  # In particular, the page fields in these footers are inside structured tags.
  def check_reference_sections
    expect(body_template).to have_attributes(
      style_ids: include("IDT", "a7"),
      sections: [sample.sections.fetch(0)] * 2,
    )
    expect(reference).to have_attributes(
      sections: have_attributes(size: 3),
      footers: include("2\n", "1\n解　2"),
    )
  end

  def page_setups
    cover = template_structure("JDT_表紙_JIS")
    [*cover.sections, body_template.sections.first, *sample.sections]
  end

  def expected_sections
    # The golden DOCX contains the body alone. The input also includes a
    # cover and a preface, whose layouts come from the two JDT templates.
    preface = body_template
    {
      sections: page_setups,
      header_layouts: preface.header_layouts.first(3) + sample.header_layouts,
      footer_layouts: preface.footer_layouts.first(3) + sample.footer_layouts,
    }
  end

  it "matches page setup, literal header and footer text and field types" do
    check_reference_sections
    expect(actual).to have_attributes(expected_sections)
  end
end
