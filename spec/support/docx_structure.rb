# frozen_string_literal: true

require "uniword"
require "zip"
require "rexml/document"
require "rexml/xpath"

# Structural snapshots ignore ZIP metadata, relationship IDs and revision IDs.
# Read the same Uniword model for both DOCX and DOTX.
class DocxStructure
  NS = {
    "w" => "http://schemas.openxmlformats.org/wordprocessingml/2006/main",
  }.freeze
  MARGINS = %w[top right bottom left header footer gutter].freeze

  attr_reader :style_ids, :sections, :headers, :footers

  def initialize(path)
    document = Uniword.load(path.to_s)
    body = REXML::Document.new(document.body.to_xml)
    @style_ids = paragraph_styles(body)
    @sections = nodes(body, "//w:sectPr").map do |section|
      section_setup(section)
    end
    read_header_footer_text(document, path)
  end

  private

  def paragraph_styles(body)
    nodes(body, "//w:p/w:pPr/w:pStyle")
      .filter_map { |style| style.attributes["w:val"] }.uniq.sort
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

  def read_header_footer_text(document, path)
    Zip::File.open(path.to_s) do |archive|
      @headers = part_texts(document.headers, archive)
      @footers = part_texts(document.footers, archive)
    end
  end

  # Preserve paragraphs (including table cells) and field result text, but not
  # field instructions. Keep duplicate/empty parts so missing parts are visible.
  # Uniword resolves the parts; read their original XML because serializing its
  # header/footer models currently drops structured document tags (page fields).
  def part_texts(parts, archive)
    parts.map do |part|
      xml = REXML::Document.new(archive.read(part.path))
      nodes(xml, "//w:p").map do |paragraph|
        nodes(paragraph, ".//w:t").map(&:text).join
      end.join("\n")
    end
  end
end
