# frozen_string_literal: true

# Extracts the JDT 2026 document profile from the JSA package under
# reference-docs/JDT2026/ into data/jis/style_inventory.yml:
#
#   * the style inventory of the ten layout templates and of the style library
#     JIS_NewStyle.dotm (word/styles.xml of each, every style classified
#     usable / unusable / conditional) and their numbering definitions;
#   * the decoded auxiliary files the JDT tool reads (CP932): StyleCheck.txt,
#     利用不可Style.txt, Nextstyle.txt, Yougolst.txt, unconditional.txt,
#     JIStemplate.ini and Version.ini.
#
#   bundle exec ruby scripts/extract_jdt2026.rb          # rewrite the file
#   bundle exec ruby scripts/extract_jdt2026.rb --check  # exit 1 on drift
#
# spec/data/jis/style_inventory_spec.rb re-runs the extraction against the
# committed package. The profile feeds the jis-2019 DocumentStyle instance
# (metanorma-jis#619, metanorma/standoc-models#62).
#
# Dependencies, both already resolved in the repository bundle (moxml through
# metanorma-utils, rubyzip through uniword). Never add them to the gemspec.

require "digest"
require "fileutils"
require "stringio"
require "yaml"
require "zip"
require "moxml"

# The style, numbering and style-rule profile of the JSA JDT 2026 package.
module Jdt2026
  ROOT = File.expand_path("..", __dir__)
  PACKAGE_DIR = File.join(ROOT, "reference-docs", "JDT2026")
  LAYOUT_DIR = File.join(PACKAGE_DIR, "ﾚｲｱｳﾄ")
  INVENTORY_PATH = File.join(ROOT, "data", "jis", "style_inventory.yml")

  # key names the template's role; file is its name under ﾚｲｱｳﾄ/.
  Template = Struct.new(:key, :file, keyword_init: true)

  TEMPLATES = [
    Template.new(key: "body", file: "JDT_本文.dotx"),
    Template.new(key: "body_mod", file: "JDT_本文_MOD.dotx"),
    Template.new(key: "body_amd_intl", file: "JDT_追補_国際規格指示有り_本文.dotx"),
    Template.new(key: "body_amd", file: "JDT_追補_国際規格指示無し_本文.dotx"),
    Template.new(key: "index", file: "JDT_索引.dotx"),
    Template.new(key: "commentary", file: "JDT_解説.dotx"),
    Template.new(key: "cover_jis", file: "JDT_表紙_JIS.dotx"),
    Template.new(key: "cover_tr", file: "JDT_表紙_TR.dotx"),
    Template.new(key: "cover_ts", file: "JDT_表紙_TS.dotx"),
    Template.new(key: "cover_amendment", file: "JDT_表紙_追補.dotx"),
  ].freeze

  # The add-in's style ribbon: the library the layout templates are cut from.
  LIBRARY = "JIS_NewStyle.dotm"

  # The tool's own data files, all CP932 text.
  STYLE_CHECK = "StyleCheck.txt"
  UNUSABLE = "利用不可Style.txt"
  NEXT_STYLE = "Nextstyle.txt"
  TERMINOLOGY = "Yougolst.txt"
  NOTATION = "unconditional.txt"
  TEMPLATE_INI = "JIStemplate.ini"
  VERSION_INI = "Version.ini"
  TEXT_ENCODING = "CP932"

  STYLES_PART = "word/styles.xml"
  NUMBERING_PART = "word/numbering.xml"
  STYLE_TYPES = %w[paragraph character table numbering].freeze
  ON = %w[1 true on].freeze

  # WordprocessingML access through Moxml.
  module Xml
    module_function

    def part(path, member)
      xml = Zip::File.open(path) { |zip| zip.get_input_stream(member).read }
      Moxml.parse(xml.force_encoding(Encoding::UTF_8))
    end

    def part?(path, member)
      Zip::File.open(path) { |zip| !zip.find_entry(member).nil? }
    end

    def attr(node, name)
      node&.attribute(name)&.value
    end

    # The w:val of a child element, e.g. child(style, "w:name").
    def child(node, path)
      attr(node&.at_xpath(path), "w:val")
    end

    def on?(node, name)
      ON.include?(attr(node, name))
    end

    def each_with(node, xpath)
      node.xpath(xpath).map { |child| yield child }
    end
  end

  # w:style records: identity, the basedOn/next/link relations and numPr.
  module Styles
    module_function

    def entries(document)
      Xml.each_with(document.root, "w:style") { |style| entry(style) }
    end

    def entry(style)
      {
        "id" => Xml.attr(style, "w:styleId"),
        "name" => Xml.child(style, "w:name"),
        "type" => Xml.attr(style, "w:type"),
      }.merge(flags(style), relations(style), num_pr(style), outline(style))
        .compact
    end

    def flags(style)
      {
        "default" => Xml.on?(style, "w:default") || nil,
        "custom_style" => Xml.on?(style, "w:customStyle") || nil,
      }
    end

    def relations(style)
      {
        "based_on" => Xml.child(style, "w:basedOn"),
        "next_style" => Xml.child(style, "w:next"),
        "linked_style" => Xml.child(style, "w:link"),
      }
    end

    # numPr is the numbering a paragraph style carries: numId plus an ilvl.
    def num_pr(style)
      num = style.at_xpath("w:pPr/w:numPr")
      return {} unless num

      {
        "num_id" => Xml.child(num, "w:numId"),
        "ilvl" => Xml.child(num, "w:ilvl"),
      }
    end

    def outline(style)
      { "outline_level" => Xml.child(style, "w:pPr/w:outlineLvl") }
    end
  end

  # w:abstractNum and w:num records.
  module Numbering
    LEVEL_FIELDS = {
      "start" => "w:start",
      "format" => "w:numFmt",
      "text" => "w:lvlText",
      "alignment" => "w:lvlJc",
      "p_style" => "w:pStyle",
      "suffix" => "w:suff",
      "is_legal" => "w:isLgl",
      "restart" => "w:lvlRestart",
    }.freeze

    module_function

    def definitions(path)
      return { "abstract_nums" => [], "nums" => [] } unless Xml.part?(path, NUMBERING_PART)

      definitions_of(Xml.part(path, NUMBERING_PART))
    end

    def definitions_of(document)
      {
        "abstract_nums" => Xml.each_with(document.root, "w:abstractNum") { |num| abstract_num(num) },
        "nums" => Xml.each_with(document.root, "w:num") { |num| num_entry(num) },
      }
    end

    def abstract_num(num)
      {
        "id" => Xml.attr(num, "w:abstractNumId"),
        "multi_level_type" => Xml.child(num, "w:multiLevelType"),
        "levels" => Xml.each_with(num, "w:lvl") { |lvl| level(lvl) },
      }.compact
    end

    def level(lvl)
      { "ilvl" => Xml.attr(lvl, "w:ilvl") }
        .merge(LEVEL_FIELDS.to_h { |key, path| [key, Xml.child(lvl, path)] }.compact)
    end

    def num_entry(num)
      {
        "id" => Xml.attr(num, "w:numId"),
        "abstract_num_id" => Xml.child(num, "w:abstractNumId"),
        "level_overrides" => Xml.each_with(num, "w:lvlOverride") { |o| override(o) },
      }.compact.reject { |_key, value| value.is_a?(Array) && value.empty? }
    end

    def override(lvl)
      {
        "ilvl" => Xml.attr(lvl, "w:ilvl"),
        "start_override" => Xml.child(lvl, "w:startOverride"),
      }.compact
    end
  end

  # How the JDT tool governs a style, read off its own rule files:
  #
  #   unusable     named in 利用不可Style.txt — the checker rejects it
  #   usable       named in StyleCheck.txt and not unusable — the checker
  #                accepts it
  #   conditional  named by neither — Word's own styles and the tool's helper
  #                styles (the list templates, the linked "(文字)" character
  #                styles), which the checker does not govern
  module Usage
    USABLE = "usable"
    UNUSABLE = "unusable"
    CONDITIONAL = "conditional"

    module_function

    def classify(name, rules)
      return UNUSABLE if rules.fetch("unusable").include?(name)

      rules.fetch("checked").include?(name) ? USABLE : CONDITIONAL
    end
  end

  # The tool's CP932 text files, decoded.
  module Auxiliary
    ROW_FIELDS = %w[from to note unconditional].freeze

    module_function

    def read(name)
      path = File.join(PACKAGE_DIR, name)
      File.read(path, encoding: TEXT_ENCODING)
        .encode(Encoding::UTF_8, invalid: :replace, undef: :replace)
    end

    def sha256(name)
      Digest::SHA256.file(File.join(PACKAGE_DIR, name)).hexdigest
    end

    # One ";"-separated line of style names, with a leading and trailing ";".
    def semicolon_list(name)
      read(name).split(";").reject(&:empty?)
    end

    # Comma-separated "style,next" rows.
    def next_style
      read(NEXT_STYLE).each_line.map(&:chomp).reject(&:empty?).map do |row|
        style, following = row.split(",", 2)
        { "style" => style, "next_style" => following }
      end
    end

    # Tab-separated rows: a term, its replacement, a note, and whether the
    # tool converts it unconditionally (1) or only reports it (0).
    def rows(name)
      read(name).each_line.map(&:chomp).reject(&:empty?).map { |row| row_entry(row) }
    end

    def row_entry(row)
      entry = ROW_FIELDS.zip(row.split("\t", -1)).to_h
      entry.merge("unconditional" => entry["unconditional"] == "1")
    end

    # An INI file: every [section] holds its lines, in order.
    def ini(name)
      lines = read(name).each_line.map(&:chomp).reject(&:empty?)
      lines.each_with_object({}) { |line, sections| ini_line(sections, line) }
    end

    def ini_line(sections, line)
      if line.start_with?("[")
        sections[line.delete_prefix("[").delete_suffix("]")] = []
      else
        sections[sections.keys.last] << line
      end
    end

    # An INI section that counts its items on its first line.
    def counted_ini(name)
      ini(name).to_h do |section, lines|
        count, *items = lines
        [section, { "count" => Integer(count), "items" => items }]
      end
    end

    # An INI file of "key=value" lines.
    def settings(name)
      ini(name).transform_values { |lines| lines.to_h { |line| line.split("=", 2) } }
    end
  end

  module Inventory
    HEADER = <<~TEXT
      # Generated by scripts/extract_jdt2026.rb from the JSA package under
      # reference-docs/JDT2026/ (JDT2026 Ver1.0, 2026.8.31). Do not edit by hand:
      #   bundle exec ruby scripts/extract_jdt2026.rb
      #
      # templates: one entry per w:style of word/styles.xml of each layout
      # template, in document order, with the usage the tool's rule files give
      # it (see style_rules). style_library is JIS_NewStyle.dotm, the style
      # ribbon. numbering: the w:abstractNum and w:num of each template.
      # terminology and notation_conversions decode Yougolst.txt and
      # unconditional.txt. sha256 pins the bytes of every file read.
      # spec/data/jis/style_inventory_spec.rb re-runs the extraction and
      # asserts this file equals it.
    TEXT

    module_function

    def build
      page(Rules.build)
    end

    def page(rules)
      {
        "package" => package,
        "templates" => TEMPLATES.map { |template| template_entry(template, rules) },
        "style_library" => style_entry("library", LIBRARY, library_path, rules),
        "numbering" => TEMPLATES.map { |template| numbering_entry(template) },
        "style_rules" => rules,
        "terminology" => Auxiliary.rows(TERMINOLOGY),
        "notation_conversions" => Auxiliary.rows(NOTATION),
        "template_ini" => Auxiliary.counted_ini(TEMPLATE_INI),
      }
    end

    def package
      { "name" => "JDT2026" }
        .merge(Auxiliary.settings(VERSION_INI).fetch("Template Information"))
    end

    def library_path
      File.join(PACKAGE_DIR, LIBRARY)
    end

    def template_entry(template, rules)
      style_entry(template.key, template.file, File.join(LAYOUT_DIR, template.file), rules)
    end

    def style_entry(key, file, path, rules)
      styles = Styles.entries(Xml.part(path, STYLES_PART))
      {
        "key" => key,
        "file" => file,
        "sha256" => Digest::SHA256.file(path).hexdigest,
        "style_counts" => counts(styles),
        "styles" => classified(styles, rules),
      }
    end

    # Every style with the usage the tool's rule files give it.
    def classified(styles, rules)
      styles.map do |style|
        style.merge("usage" => Usage.classify(style["name"], rules))
      end
    end

    def counts(styles)
      tally = styles.group_by { |style| style["type"] }
      STYLE_TYPES.to_h { |type| [type, tally.fetch(type, []).size] }
    end

    def numbering_entry(template)
      { "key" => template.key }
        .merge(Numbering.definitions(File.join(LAYOUT_DIR, template.file)))
    end
  end

  # The rule files, as the tool reads them.
  module Rules
    FILES = [STYLE_CHECK, UNUSABLE, NEXT_STYLE, TERMINOLOGY, NOTATION, TEMPLATE_INI,
             VERSION_INI].freeze

    module_function

    def build
      {
        "checked" => Auxiliary.semicolon_list(STYLE_CHECK),
        "unusable" => Auxiliary.semicolon_list(UNUSABLE),
        "next_style" => Auxiliary.next_style,
        "files" => FILES.to_h { |name| [name, Auxiliary.sha256(name)] },
      }
    end
  end

  # YAML with one line per record: the named collections are emitted in flow style.
  module Yaml
    FLOW_COLLECTIONS = %w[styles levels nums level_overrides style_counts next_style
                          terminology notation_conversions].freeze

    module_function

    def render(data, header)
      stream = Psych.parse_stream(Psych.dump(data))
      flow!(stream, FLOW_COLLECTIONS)
      io = StringIO.new
      Psych::Visitors::Emitter.new(io, line_width: -1).accept(stream)
      "#{header}#{io.string}"
    end

    # Stream and Document only lead to the mappings that carry the collections.
    def flow!(node, keys)
      case node
      when Psych::Nodes::Mapping
        mark_collections!(node, keys)
        node.children.each { |child| flow!(child, keys) }
      when Psych::Nodes::Sequence, Psych::Nodes::Document, Psych::Nodes::Stream
        node.children.each { |child| flow!(child, keys) }
      end
    end

    def mark_collections!(mapping, keys)
      mapping.children.each_slice(2) do |key, value|
        flow_records!(value) if keys.include?(key.value)
      end
    end

    def flow_records!(value)
      case value
      when Psych::Nodes::Mapping
        value.style = Psych::Nodes::Mapping::FLOW
      when Psych::Nodes::Sequence
        value.children.each do |record|
          record.style = Psych::Nodes::Mapping::FLOW if record.is_a?(Psych::Nodes::Mapping)
        end
      end
    end
  end

  module Cli
    USAGE = "Usage: bundle exec ruby scripts/extract_jdt2026.rb [--check]".freeze

    module_function

    def run(argv)
      return warn(USAGE) unless argv.empty? || argv == ["--check"]

      fresh = Yaml.render(Inventory.build, Inventory::HEADER)
      argv == ["--check"] ? check(fresh) : write(fresh)
    end

    def check(fresh)
      return true if File.exist?(INVENTORY_PATH) && File.read(INVENTORY_PATH) == fresh

      warn "Out of date, run scripts/extract_jdt2026.rb"
      false
    end

    def write(content)
      FileUtils.mkdir_p(File.dirname(INVENTORY_PATH))
      File.write(INVENTORY_PATH, content, encoding: "UTF-8")
      warn "Wrote #{INVENTORY_PATH.sub("#{ROOT}/", "")}"
      true
    end
  end
end

exit(Jdt2026::Cli.run(ARGV)) if __FILE__ == $PROGRAM_NAME
