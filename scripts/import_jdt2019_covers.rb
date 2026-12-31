# frozen_string_literal: true

require "fileutils"
require "nokogiri"
require "zip"

# Extract portable Word bodies. Style IDs and relationships are local to
# each DOTX, so keep paragraph style names and omit package-bound objects.
class Jdt2019Cover
  SOURCE = File.expand_path("../reference-docs/JDT2019/ﾚｲｱｳﾄ", __dir__)
  OUTPUT = File.expand_path("../data/jis/covers", __dir__)
  VARIANTS = { jis: "JIS", tr: "TR", ts: "TS", amd: "追補" }.freeze

  def initialize(source)
    Zip::File.open(source) do |archive|
      styles = Nokogiri::XML(archive.read("word/styles.xml"))
      @names = styles.xpath("//w:style").to_h do |style|
        [style["w:styleId"], style.at_xpath("w:name")["w:val"]]
      end
      @body = Nokogiri::XML(archive.read("word/document.xml")).at_xpath("//w:body")
    end
  end

  def write(path)
    extract_notices
    clean_paragraphs
    clean_sections
    @body.xpath(".//@*[starts-with(local-name(), 'rsid')] | " \
                ".//@w14:paraId | .//@w14:textId").remove
    File.write(path, layout_xml)
  end

  private

  # Word stores the inside-cover notice in both DrawingML and a VML
  # fallback. Keep one copy in the text flow, including the drafter slots.
  def extract_notices
    @body.xpath("w:p[.//w:txbxContent]").each do |anchor|
      notice = anchor.at_xpath(".//w:txbxContent")
      notice.xpath("w:p").each { |p| anchor.add_previous_sibling(p) }
      anchor.remove
    end
  end

  def clean_paragraphs
    @body.xpath("w:bookmarkEnd").remove
    @body.xpath(".//w:p").each { |paragraph| clean_paragraph(paragraph) }
    # The template pads the floating notice with empty lines. The extracted
    # notice already occupies those lines in the document flow.
    @body.xpath("w:p[not(*)]").remove
  end

  def clean_paragraph(paragraph)
    style = paragraph.at_xpath("w:pPr/w:pStyle")
    name = style && @names.fetch(style["w:val"])
    style["w:val"] = name if style
    text = paragraph.xpath("w:r/w:t").text
    paragraph.xpath("*[not(self::w:pPr)] | w:pPr/w:rPr | w:pPr/w:numPr")
      .remove
    add_text(paragraph, text) if fixed_text?(name, text)
  end

  # Leave variable fields empty, including the sample dates, price,
  # drafting organizations and committee names supplied in the DOTX.
  def fixed_text?(name, text)
    return false if text.empty?
    return text.match?(/\A[　 ]*なお，|\A標準仕様書\(TS\)/) if name == "記事欄＿段落"
    return false if name&.match?(/年月日|期限|原案作成|審議部会|編集兼発行人名|定価/)

    !text.match?(/XXXX|○○|第一部会／/)
  end

  def add_text(paragraph, text)
    child(child(paragraph, "r"), "t").content = text
  end

  def child(parent, name)
    node = Nokogiri::XML::Node.new(name, @body.document)
    node.namespace = @body.namespace
    parent.add_child(node)
  end

  def clean_sections
    @body.xpath(".//w:headerReference | .//w:footerReference | " \
                ".//w:pgNumType | .//w:titlePg | w:sectPr/w:type").remove
    # The English back cover is followed by the document body. Its page
    # setup belongs on a paragraph break instead of the document's sectPr.
    last = @body.at_xpath("w:sectPr")
    child(child(@body, "p"), "pPr").add_child(last)
  end

  def layout_xml
    blocks = @body.element_children.map do |node|
      node.to_xml(indent: 0, save_with: 0)
    end
    [%(<w:body xmlns:w="#{@body.namespace.href}">), *blocks, "</w:body>", ""]
      .join("\n")
  end
end

FileUtils.mkdir_p(Jdt2019Cover::OUTPUT)
Jdt2019Cover::VARIANTS.each do |key, name|
  source = File.join(Jdt2019Cover::SOURCE, "JDT_表紙_#{name}.dotx")
  Jdt2019Cover.new(source).write(File.join(Jdt2019Cover::OUTPUT,
                                           "cover-#{key}.xml"))
end
