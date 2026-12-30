# frozen_string_literal: true

require "rexml/document"
require "rexml/xpath"
require "zip"

# The body template already includes the preface. Ship just the opening
# section and its related parts from the other layouts, without sample text.
module Jdt2019Sections
  SOURCE = File.expand_path("../reference-docs/JDT2019/ﾚｲｱｳﾄ", __dir__)
  OUTPUT = File.expand_path("../data/jis/sections.zip", __dir__)
  LAYOUTS = {
    "cover-jis" => "表紙_JIS", "cover-tr" => "表紙_TR",
    "cover-ts" => "表紙_TS", "cover-amd" => "表紙_追補",
    "commentary" => "解説", "index" => "索引"
  }.freeze

  def self.write
    Zip::OutputStream.open(OUTPUT) do |output|
      LAYOUTS.each do |key, name|
        Zip::File.open(File.join(SOURCE, "JDT_#{name}.dotx")) do |source|
          extract(source, key, output)
        end
      end
    end
  end

  def self.opening_section(source)
    document = REXML::Document.new(source.read("word/document.xml"))
    section = REXML::XPath.first(document, "//w:sectPr")
    %w[w r].each do |prefix|
      section.add_namespace(prefix, section.namespace(prefix))
    end
    section
  end

  def self.relationships(source)
    rels = REXML::Document.new(source.read("word/_rels/document.xml.rels"))
    rels.root.elements.to_h do |rel|
      [rel.attributes["Id"], rel.attributes["Target"]]
    end
  end

  def self.extract(source, key, output)
    section = opening_section(source)
    write_part(output, "#{key}/section.xml", section.to_s)
    targets = relationships(source)
    section.each_element_with_attribute("r:id") do |ref|
      target = targets.fetch(ref.attributes["r:id"])
      write_part(output, "#{key}/#{ref.attributes['r:id']}.xml",
                 source.read("word/#{target}"))
    end
  end

  def self.write_part(output, path, content)
    entry = Zip::Entry.new("", path)
    entry.time = Zip::DOSTime.new(1980, 1, 1)
    output.put_next_entry(entry)
    output.write(content)
  end
end

Jdt2019Sections.write
