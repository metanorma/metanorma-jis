# frozen_string_literal: true

module IsoDoc
  module Jis
    module Docx
      # Adds paragraph-level section breaks, preserving the template's
      # running heads and grid while allowing page orientation to change.
      class SectionManager
        SECTION_LAYOUTS = {
          portrait: :portrait,
          landscape: :landscape,
          cover: :portrait,
          front_matter: :portrait,
          body: :portrait,
          commentary: :portrait,
        }.freeze

        PAGE_WIDTH_A4 = 11_906
        PAGE_HEIGHT_A4 = 16_838
        TEMPLATE_PROPERTIES = %i[header_references footer_references title_pg
                                 columns doc_grid footnote_columns].freeze
        PAGE_MARGINS = {
          # JDT2023/ひな形/A4縦 blanks and data/jis/template.docx, in twips.
          portrait: { top: 1644, bottom: 1588, left: 1247, right: 1247,
                      header: 907, footer: 1134, gutter: 0 },
          # JDT2023/ひな形/A4横/A4横白紙ひな形.docx page setup, in twips.
          landscape: { top: 1247, bottom: 1247, left: 1588, right: 1644,
                       header: 0, footer: 0, gutter: 0 },
        }.freeze

        def initialize(doc)
          @doc = doc
        end

        def insert_section_break(layout_key)
          layout = SECTION_LAYOUTS[layout_key]
          return unless layout

          para = Uniword::Builder::ParagraphBuilder.new
          para.model.properties = Uniword::Wordprocessingml::ParagraphProperties.new(
            section_properties: build_sect_pr(layout),
          )
          @doc << para
        end

        private

        def build_sect_pr(layout)
          props = template_properties
          props.page_size = page_size(layout)
          props.page_margins = Uniword::Wordprocessingml::PageMargins.new(
            **PAGE_MARGINS.fetch(layout),
          )
          props
        end

        def page_size(layout)
          dimensions = [PAGE_WIDTH_A4, PAGE_HEIGHT_A4]
          dimensions.reverse! if layout == :landscape
          Uniword::Wordprocessingml::PageSize.new(
            width: dimensions.first, height: dimensions.last,
            orientation: layout.to_s
          )
        end

        def template_properties
          props = Uniword::Wordprocessingml::SectionProperties.new
          template = @doc.model.body.section_properties
          return props unless template

          copy = Uniword::Wordprocessingml::SectionProperties.from_xml(template.to_xml)
          TEMPLATE_PROPERTIES.each do |name|
            props.public_send("#{name}=", copy.public_send(name))
          end
          props
        end
      end
    end
  end
end
