# frozen_string_literal: true

require "spec_helper"
require "metanorma/jis"
require "nokogiri"
require "yaml"
require "uniword"
require "zip"

# The spec path follows the library's metanorma/ directory.
RSpec.describe Metanorma::Jis::Docx::StyleResolver do # rubocop:disable RSpec/SpecFilePathFormat
  subject(:resolver) { described_class.new }

  let(:data_dir) { Metanorma::Jis::Docx::StyleMapping::DATA_DIR }
  let(:paragraph_style_names) do
    paragraph_styles(Metanorma::Jis::Docx::StyleMapping.template_path)
  end
  let(:commentary_styles) do
    paragraph_styles(File.join(data_dir, "jdt2026/commentary.docx"))
  end
  let(:commentary_ids) do
    inventory = YAML.safe_load_file(File.join(data_dir, "style_inventory.yml"))
    template = inventory.fetch("templates").find do |entry|
      entry.fetch("key") == "commentary"
    end
    template.fetch("styles").filter_map do |style|
      style.values_at("name", "id") if style.fetch("type") == "paragraph"
    end.to_h
  end

  let(:template) do
    Uniword.load(Metanorma::Jis::Docx::StyleMapping.template_path(:jis))
  end

  let(:template_style_names) do
    template.styles_configuration.styles.to_h { |s| [s.styleId, s.name&.val] }
  end

  let(:expected_styles) do
    {
      body_text: "段落", body_text_noindent: "字下げなし段落",
      group_heading: "くくり見出し", heading1: "序文", heading2: "箇条２",
      heading3: "箇条３", heading9: "箇条８"
    }
  end

  def paragraph_styles(path)
    Zip::File.open(path) do |zip|
      styles = Nokogiri::XML(zip.read("word/styles.xml"))
      styles.xpath("//w:style[@w:type='paragraph']").to_h do |style|
        [style["w:styleId"], style.at_xpath("w:name")["w:val"]]
      end
    end
  end

  {
    definition: "定義リスト",
    definition_term: "定義リスト",
    definition_body: "定義リスト",
    group_heading: "くくり見出し",
    body_text_noindent: "字下げなし段落",
    layout_spacer: "レイアウト調整用",
    units: "単位",
  }.each do |key, style_name|
    it "resolves #{key} to #{style_name} shared with JDT2026 commentary",
       :aggregate_failures do
      name = paragraph_style_names.fetch(resolver.lookup(key))
      expect(name).to eq(style_name)
      id = commentary_ids.fetch(name)
      expect(commentary_styles.fetch(id)).to eq(style_name)
    end
  end

  {
    example: "図表説明＿例１",
    table_title: "表題（付表）",
    table_header: "表内＿段落（中央）",
    table_body: "表内＿段落",
    figure_title: "図題",
    terms: "用語項目",
    term_num: "用語及び定義＿用語（番号）",
    annex: "附属書見出し",
    annex_clause1: "箇条１",
    bibliography: "参考文献タイトル",
    biblio_entry: "参考１",
  }.each do |key, style_name|
    it "resolves #{key} to #{style_name} in the JDT2019 body" do
      expect(paragraph_style_names.fetch(resolver.paragraph_style(key)))
        .to eq(style_name)
    end
  end

  it "resolves paragraph styles against the template the adapter loads" do
    bound = resolver.for_template(template)
    names = expected_styles.keys.to_h do |key|
      [key, template_style_names.fetch(bound.paragraph_style(key))]
    end
    expect(names).to eq(expected_styles)
  end

  def names_by_id(document)
    document.styles_configuration.styles.to_h { |s| [s.styleId, s.name&.val] }
  end

  def bound_names(key)
    path = Metanorma::Jis::Docx::StyleMapping.template_path(key)
    names = names_by_id(document = Uniword.load(path))
    mapping = resolver.for_template(document).mapping
    %w[paragraph_styles character_styles].map do |type|
      mapping.fetch(type).transform_values { |id| names[id] }
    end
  end

  def declared_names(absent)
    paragraphs, characters = resolver.mapping
      .values_at("paragraph_style_names", "character_style_names")
    [paragraphs.merge(absent.to_h { |key| [key, nil] }), characters]
  end

  # An ID left over from another template names an unrelated style here.
  absent = %w[figure_title_commentary figure_title_annex table_title
              biblio_entry]
  { jis: [], body: absent, "body-mod": absent, "body-amd": absent,
    "body-amd-intl": absent, "body-amd-no-intl": absent }
    .each do |key, missing|
    it "binds every key to its named style in #{key}" do
      expect(bound_names(key)).to eq(declared_names(missing))
    end
  end

  it "uses the local 単位 style when rendering JDT2026 commentary" do
    path = Metanorma::Jis::Docx::StyleMapping.template_path(:commentary)
    bound = resolver.for_template(Uniword.load(path))
    expect(bound.paragraph_style(:units)).to eq(commentary_ids.fetch("単位"))
  end

  it "keeps group headings distinct from numbered clause headings" do
    clause_styles = (2..9).map { |level| resolver.lookup("heading#{level}") }
    expect(clause_styles).not_to include(resolver.lookup(:group_heading))
  end
end
