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

  attr_reader :style_ids, :sections, :headers, :footers

  def initialize(path)
    path = path.to_s
    document = Uniword.load(path)
    Zip::File.open(path) do |archive|
      read_body(archive.read("word/document.xml"))
      @headers = part_texts(document.headers, archive)
      @footers = part_texts(document.footers, archive)
    end
  end

  private

  def read_body(xml)
    body = REXML::Document.new(xml)
    @style_ids = nodes(body, "//w:p/w:pPr/w:pStyle")
      .filter_map { |style| style.attributes["w:val"] }.uniq.sort
    @sections = nodes(body, "//w:sectPr").map do |section|
      section_setup(section)
    end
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

  # Preserve paragraphs (including table cells) and field result text, but not
  # field instructions. Keep duplicate/empty parts so missing parts are visible.
  def part_texts(parts, archive)
    parts.map do |part|
      xml = REXML::Document.new(archive.read(part.path))
      nodes(xml, "//w:p").map do |paragraph|
        nodes(paragraph, ".//w:t").map(&:text).join
      end.join("\n")
    end
  end
end
