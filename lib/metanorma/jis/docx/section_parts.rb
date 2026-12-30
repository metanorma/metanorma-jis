# frozen_string_literal: true

require "uniword"
require "zip"

module Metanorma
  module Jis
    module Docx
      # JDT_解説 and JDT_索引 have their own relationship and style IDs.
      # Import each opening section with its first, even and odd page parts.
      class SectionParts
        Wml = Uniword::Wordprocessingml
        ARCHIVE = File.expand_path("../../../../data/jis/sections.zip", __dir__)
        PAGE_PROPERTIES = { commentary: "解説P", index: "索P" }.freeze

        def initialize(root, cover)
          @cover = cover
          @root = root
          @parts = root.header_footer_parts
        end

        def load(layout)
          layout = cover_key if layout == :cover
          Zip::File.open(ARCHIVE) do |archive|
            xml = archive.read("#{layout}/section.xml")
            section = Wml::SectionProperties.from_xml(xml)
            attach(archive, layout, section.header_references, :header)
            attach(archive, layout, section.footer_references, :footer)
            offset = PAGE_PROPERTIES[layout]
            property(offset, "1") if offset
            section
          end
        end

        def fill_headers
          return unless @cover

          identifier = @cover.docidentifier || @cover.docnumber
          return if identifier.to_s.empty?

          property("規格番号", identifier)
          property("IDT番号", "")
          @root.headers.each do |header|
            header.paragraphs.each do |paragraph|
              cache_identifier(paragraph, identifier)
            end
          end
        end

        private

        def cover_key
          TemplateRouter::ROUTES.dig(@cover&.doctype, "cover") || "cover-jis"
        end

        def attach(archive, layout, references, kind)
          klass = kind == :header ? Wml::Header : Wml::Footer
          references.each do |ref|
            content = klass.from_xml(archive.read("#{layout}/#{ref.r_id}.xml"))
            apply_styles(content, kind)
            add_part(ref, layout, kind, content)
          end
        end

        def add_part(ref, layout, kind, content)
          # Uniword resolves this placeholder across all sections on save.
          ref.r_id = "#{layout}_#{kind}_#{ref.type}"
          @parts << Uniword::Docx::HeaderFooterPart.new(
            kind: kind, type: ref.type, content: content,
            target: @parts.next_target(kind), r_id: ref.r_id
          )
        end

        def styles
          @styles ||= @root.styles_configuration.styles.to_h do |s|
            [s.name&.val, s.styleId]
          end
        end

        # The only character style in these parts is Word's page number.
        def apply_styles(content, kind)
          content.paragraphs.each do |paragraph|
            paragraph.style.value = styles.fetch(kind.to_s)
            page_number_styles(paragraph).each do |style|
              style.value = styles.fetch("page number")
            end
          end
        end

        def page_number_styles(paragraph)
          paragraph.runs.filter_map { |run| run.properties&.style }
        end

        def property(name, value)
          @root.custom_properties ||= Uniword::Ooxml::CustomProperties.new
          properties = @root.custom_properties.properties
          properties.reject! { |prop| prop.name == name }
          string = Uniword::Ooxml::Types::VariantTypes::VtLpwstr
          properties << Uniword::Ooxml::CustomProperty.new(
            fmtid: "{D5CDD505-2E9C-101B-9397-08002B2CF9AE}",
            pid: (properties.map(&:pid).max || 1) + 1, name: name,
            lpwstr: string.new(value: value)
          )
        end

        # The outer IF for 規格番号 contains nested DOCPROPERTY and STYLEREF
        # fields. Cache its result for readers that do not refresh Word fields.
        def cache_identifier(paragraph, identifier)
          runs = paragraph.runs
          return unless runs.any? { |r| identifier_instruction?(r) }

          index = outer_field_end(runs)
          return unless index

          separator = Wml::FieldChar.new(fldCharType: "separate")
          text = Wml::Text.new(content: identifier)
          runs.insert(index, Wml::Run.new(field_char: separator),
                      Wml::Run.new(text: [text]))
          paragraph.element_order = nil
        end

        def identifier_instruction?(run)
          run.instr_text&.text&.include?("規格番号")
        end

        def outer_field_end(runs)
          depth = 0
          runs.find_index do |run|
            case run.field_char&.fldCharType
            when "begin" then depth += 1
            when "end" then depth -= 1
            else next
            end
            depth.zero?
          end
        end
      end
    end
  end
end
