# frozen_string_literal: true

require "uniword"
require "zip"
require "rexml/document"
require "rexml/xpath"

# Structural snapshots ignore ZIP metadata, relationship IDs and revision IDs.
# Uniword resolves the parts. Read the original XML to retain namespace
# declarations and structured document tags (including page field results).
class DocxStructure
  NS = {
    "w" => "http://schemas.openxmlformats.org/wordprocessingml/2006/main",
  }.freeze
  MARGINS = %w[top right bottom left header footer gutter].freeze

  attr_reader :style_ids, :sections

  def initialize(path)
    path = path.to_s
    document = Uniword.load(path)
    Zip::File.open(path) do |archive|
      read_body(archive.read("word/document.xml"))
      @header_parts = read_parts(document.headers, archive)
      @footer_parts = read_parts(document.footers, archive)
    end
  end

  def headers = @header_parts.map(&:text)
  def footers = @footer_parts.map(&:text)
  def header_layouts = @header_parts.map(&:layout)
  def footer_layouts = @footer_parts.map(&:layout)

  # Match the complete paragraph text across Word runs, including table cells.
  def paragraph_styles(*patterns)
    patterns.to_h do |pattern|
      matches = @paragraphs.select { |text, _| pattern.match?(text) }
      [pattern, matches.map(&:last).uniq]
    end
  end

  private

  def read_body(xml)
    body = REXML::Document.new(xml)
    @paragraphs = nodes(body, "//w:p").map do |paragraph|
      [paragraph_text(paragraph), paragraph_style(paragraph)]
    end
    @style_ids = @paragraphs.filter_map(&:last).uniq.sort
    @sections = nodes(body, "//w:sectPr").map do |section|
      section_setup(section)
    end
  end

  def paragraph_text(paragraph)
    nodes(paragraph, ".//w:t").map(&:text).join
  end

  def paragraph_style(paragraph)
    style = nodes(paragraph, "w:pPr/w:pStyle").first
    style&.attributes&.[]("w:val")
  end

  def nodes(xml, path)
    REXML::XPath.match(xml, path, NS)
  end

  # Dimensions and margins are in twips. An omitted orientation means portrait.
  # Other omitted values remain nil rather than inventing page defaults.
  def section_setup(section)
    size = nodes(section, "w:pgSz").first
    margins = nodes(section, "w:pgMar").first
    {
      width: integer_attribute(size, "w"),
      height: integer_attribute(size, "h"),
      orientation: size&.attributes&.[]("w:orient") || "portrait",
      margins: MARGINS.to_h do |name|
        [name.to_sym, integer_attribute(margins, name)]
      end,
    }
  end

  def integer_attribute(element, name)
    value = element&.attributes&.[]("w:#{name}")
    Integer(value) if value
  end

  def read_parts(parts, archive)
    parts.map do |part|
      xml = REXML::Document.new(archive.read(part.path))
      paragraphs = nodes(xml, "//w:p")
      text = paragraphs.map { |p| paragraph_text(p) }.join("\n")
      HeaderFooter.new(text, FieldLayout.new.read(paragraphs))
    end
  end

  HeaderFooter = Data.define(:text, :layout)

  # Word caches results such as page numbers and property lookup errors.
  # Compare literal text and outer field types, keeping the raw text above.
  class FieldLayout
    def initialize
      @depth = 0
    end

    def read(paragraphs)
      paragraphs.map do |paragraph|
        @line = +""
        visit(paragraph)
        @line
      end.join("\n")
    end

    private

    def visit(node)
      case node.expanded_name
      when "w:fldSimple" then field(node.attributes["w:instr"])
      when "w:fldChar" then boundary(node.attributes["w:fldCharType"])
      when "w:instrText" then instruction(node.text)
      when "w:t" then literal(node.text)
      else node.each_element { |child| visit(child) }
      end
    end

    def instruction(text)
      @code << text.to_s if @depth == 1
    end

    def literal(text)
      @line << text.to_s if @depth.zero?
    end

    def boundary(type)
      case type
      when "begin"
        @code = +"" if @depth.zero?
        @depth += 1
      when "end"
        @depth -= 1
        field(@code)
      end
    end

    def field(instruction)
      @line << "{#{instruction.split.first.upcase}}" if @depth.zero?
    end
  end
end
