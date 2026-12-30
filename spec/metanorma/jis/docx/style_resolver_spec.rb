# frozen_string_literal: true

require "spec_helper"
require "metanorma/jis"
require "yaml"
require "uniword"

# The spec path follows the library's metanorma/ directory.
RSpec.describe Metanorma::Jis::Docx::StyleResolver do # rubocop:disable RSpec/SpecFilePathFormat
  subject(:resolver) { described_class.new }

  let(:paragraph_style_names) do
    inventory = YAML.safe_load_file(
      File.join(Metanorma::Jis::Docx::StyleMapping::DATA_DIR, "style_inventory.yml"),
    )
    template = inventory.fetch("templates").find do |entry|
      entry.fetch("key") == "commentary"
    end
    template.fetch("styles").select { |style| style.fetch("type") == "paragraph" }
      .to_h { |style| style.values_at("id", "name") }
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
      group_heading: "くくり見出し", heading1: "章", heading2: "箇条１",
      heading9: "箇条８", note: "注記１＿段落", example: "例１＿段落",
      figure_title: "図題"
    }
  end

  {
    definition: "定義リスト",
    definition_term: "定義リスト",
    definition_body: "定義リスト",
    group_heading: "くくり見出し",
    body_text_noindent: "字下げなし段落",
    layout_spacer: "レイアウト調整用",
  }.each do |key, style_name|
    it "resolves #{key} to #{style_name} in the JDT2026 commentary template" do
      expect(paragraph_style_names[resolver.lookup(key)]).to eq(style_name)
    end
  end

  it "resolves paragraph styles against the template the adapter loads" do
    bound = resolver.for_template(template)
    names = expected_styles.keys.to_h do |key|
      [key, template_style_names.fetch(bound.paragraph_style(key))]
    end
    expect(names).to eq(expected_styles)
  end

  it "keeps group headings distinct from numbered clause headings" do
    clause_styles = (2..9).map { |level| resolver.lookup("heading#{level}") }
    expect(clause_styles).not_to include(resolver.lookup(:group_heading))
  end
end
