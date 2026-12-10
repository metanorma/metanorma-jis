# frozen_string_literal: true

# The JDT 2026 profile data stays in sync with the JSA package it was
# derived from (metanorma-jis#619):
#
# * data/jis/style_inventory.yml equals a fresh extraction from
#   reference-docs/JDT2026/, so a new package cannot land unnoticed;
# * every style of the ten layout templates carries exactly one usage, and
#   the usage follows the tool's own rule files.
#
# The profile feeds the jis-2019 DocumentStyle instance
# (metanorma/standoc-models#62).

require_relative "../../spec_helper"
require "digest"
require "yaml"
require_relative "../../../scripts/extract_jdt2026"

RSpec.describe Jdt2026 do
  let(:inventory) { YAML.load_file(Jdt2026::INVENTORY_PATH) }
  let(:templates) { inventory["templates"] }
  let(:sources) { templates + [inventory["style_library"]] }
  let(:style_rules) { inventory["style_rules"] }
  let(:all_names) { sources.flat_map { |s| s["styles"].map { |style| style["name"] } }.uniq }

  def style_of(key, name)
    template = sources.find { |source| source["key"] == key }
    template["styles"].find { |style| style["name"] == name }
  end

  # The usage the tool's rule files give a style.
  def expected_usage(name)
    return "unusable" if style_rules["unusable"].include?(name)

    style_rules["checked"].include?(name) ? "usable" : "conditional"
  end

  # The styles bound to a numbering list; num_id 0 is "no numbering".
  def numbered_styles(template)
    bound = template["styles"].select { |style| style["num_id"] }
    bound.reject { |style| style["num_id"] == "0" }
  end

  describe "data/jis/style_inventory.yml" do
    it "equals a fresh extraction from the package" do
      expect(inventory).to eq(Jdt2026::Inventory.build)
    end

    it "lists the ten layout templates, each carrying 519 to 529 styles" do
      files = Dir.children(Jdt2026::LAYOUT_DIR).grep(/\.dotx\z/).sort
      expect(templates.map { |template| template["file"] })
        .to eq(Jdt2026::TEMPLATES.map(&:file))
      expect(files).to eq(templates.map { |template| template["file"] }.sort)
      templates.each do |template|
        expect(template["styles"].size).to be_between(519, 529)
        expect(template["style_counts"].values.sum).to eq(template["styles"].size)
      end
    end

    it "carries the style library JIS_NewStyle.dotm with 528 styles" do
      expect(inventory["style_library"]["file"]).to eq(Jdt2026::LIBRARY)
      expect(inventory["style_library"]["styles"].size).to eq(528)
    end

    it "reads the package version" do
      expect(inventory["package"]).to eq(
        "name" => "JDT2026",
        "version" => "1.0 (2026.8.31)",
        "copyright" => "Copyright（C）Japanese Standards Association, 2026 ",
      )
    end

    it "pins the bytes of every template, the library and the rule files" do
      sources.each do |source|
        dir = source["key"] == "library" ? Jdt2026::PACKAGE_DIR : Jdt2026::LAYOUT_DIR
        path = File.join(dir, source["file"])
        expect(Digest::SHA256.file(path).hexdigest).to eq(source["sha256"])
      end
      style_rules["files"].each do |name, sha256|
        path = File.join(Jdt2026::PACKAGE_DIR, name)
        expect(Digest::SHA256.file(path).hexdigest).to eq(sha256)
      end
    end
  end

  describe "style classification" do
    it "gives every style the usage the tool's rule files call for" do
      sources.each do |source|
        source["styles"].each do |style|
          expect(style["usage"]).to eq(expected_usage(style["name"]))
        end
      end
    end

    it "finds the same nine unusable JDT styles in every source" do
      forbidden = sources.map do |source|
        source["styles"].select { |style| style["usage"] == "unusable" }
          .map { |style| style["name"] }.sort
      end
      expect(forbidden.uniq.size).to eq(1)
      expect(forbidden.first).to contain_exactly(
        "印刷会社名", "定義リスト", "図表説明＿定義リスト",
        "図表説明＿例注参備１＿定義リスト", "例注参備１＿定義リスト",
        "例注参備２＿定義リスト", "例注参備３＿定義リスト",
        "表内＿定義リスト", "表内＿例注参備１＿定義リスト",
      )
    end

    it "counts 366 usable styles in every layout template" do
      templates.each do |template|
        usable = template["styles"].count { |style| style["usage"] == "usable" }
        expect(usable).to eq(366)
      end
    end

    it "leaves the clause headings unnumbered: JIS clause numbers are typed" do
      clauses = %w[箇条１ 箇条２ 箇条３ 箇条４ 箇条５ 箇条６ 箇条７ 箇条８]
      clauses.each do |name|
        expect(style_of("body", name)).not_to have_key("num_id"), "#{name} is numbered"
      end
      # the navigation pane shows the first seven levels
      clauses.first(7).each_with_index do |name, index|
        expect(style_of("body", name)["outline_level"]).to eq(index.to_s)
      end
      expect(style_of("body", "箇条８")["outline_level"]).to be_nil
    end
  end

  describe "the decoded rule files" do
    it "reads StyleCheck.txt as 530 unique names and 利用不可Style.txt as 83" do
      expect(style_rules["checked"].size).to eq(530)
      expect(style_rules["checked"].uniq).to eq(style_rules["checked"])
      expect(style_rules["unusable"].size).to eq(83)
      # every forbidden style is one the checker knows
      expect(style_rules["checked"] & style_rules["unusable"])
        .to eq(style_rules["unusable"])
    end

    it "shows that 74 of the 83 forbidden styles no longer exist in JDT2026" do
      expect(style_rules["unusable"] & all_names).to contain_exactly(
        "印刷会社名", "定義リスト", "図表説明＿定義リスト",
        "図表説明＿例注参備１＿定義リスト", "例注参備１＿定義リスト",
        "例注参備２＿定義リスト", "例注参備３＿定義リスト",
        "表内＿定義リスト", "表内＿例注参備１＿定義リスト",
      )
    end

    it "reads Nextstyle.txt as 33 next-style pairs of existing styles" do
      pairs = style_rules["next_style"]
      expect(pairs.size).to eq(33)
      expect(pairs).to include("style" => "ダーシ１", "next_style" => "ダーシ１＿段落")
      expect(pairs.flat_map(&:values) - all_names).to be_empty
    end

    it "decodes Yougolst.txt as 362 reported terminology rows" do
      terminology = inventory["terminology"]
      expect(terminology.size).to eq(362)
      expect(terminology).to include(
        "from" => "一個", "to" => "1個", "note" => "", "unconditional" => false,
      )
      expect(terminology.none? { |row| row["unconditional"] }).to be(true)
    end

    it "decodes unconditional.txt as 204 unconditional notation conversions" do
      notation = inventory["notation_conversions"]
      expect(notation.size).to eq(204)
      expect(notation).to include(
        "from" => "、", "to" => "，", "note" => "", "unconditional" => true,
      )
      expect(notation).to all(include("unconditional" => true))
    end

    it "decodes JIStemplate.ini with every section's count matching its items" do
      ini = inventory["template_ini"]
      expect(ini["group_abbreviation"]).to eq(
        "count" => 3, "items" => %w[ISO IEC ISO/IEC],
      )
      ini.each_value { |section| expect(section["items"].size).to eq(section["count"]) }
    end
  end

  describe "numbering" do
    it "resolves every numbered style to a num of its own template" do
      templates.each do |template|
        numbering = inventory["numbering"].find { |n| n["key"] == template["key"] }
        ids = numbering["nums"].map { |num| num["id"] }
        numbered_styles(template).each do |style|
          message = "#{style['name']} in #{template['key']} resolves to no num"
          expect(ids).to include(style["num_id"]), message
        end
      end
    end
  end
end
