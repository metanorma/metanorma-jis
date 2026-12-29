# frozen_string_literal: true

module Metanorma
  module Jis
    module Docx
      # Manages the three-section DOCX layout:
      #   1. Cover page — no headers/footers, no page numbering
      #   2. Front matter — Japanese page numbers (iroha or arabic)
      #   3. Body — Arabic page numbers starting at 1
      #
      # Each section break is a sectPr attached to the last paragraph of
      # the section. SectionManager binds headers/footers from the
      # template to the appropriate sectPr via HeaderReference /
      # FooterReference, preserving the template's grid while allowing
      # page orientation to change.
      #
      # Adding a new section layout = adding one entry to SECTION_LAYOUTS.
      class SectionManager
        SECTION_LAYOUTS = {
          portrait: { orientation: :portrait, headers: true, footers: true },
          landscape: { orientation: :landscape, headers: true, footers: true },
          cover: { page_numbering: nil, headers: false, footers: false },
          front_matter: { page_numbering: :lower_letter, headers: true,
                          footers: true },
          body: { page_numbering: :decimal, headers: true, footers: true },
          commentary: { page_numbering: :decimal_restart, headers: true,
                        footers: true },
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

        # Inserts a section break with the given layout.
        # Binds headers/footers from the template when configured.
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
          props.header_references.clear unless layout[:headers]
          props.footer_references.clear unless layout[:footers]
          props.page_numbering = page_numbering(layout[:page_numbering])
          apply_page_setup(props, layout[:orientation])
          props
        end

        def apply_page_setup(props, orientation)
          props.page_size = page_size(orientation || :portrait)
          props.page_margins = Uniword::Wordprocessingml::PageMargins.new(
            **margins(orientation),
          )
        end

        def margins(orientation)
          return PAGE_MARGINS.fetch(orientation) if orientation

          { top: 1797, bottom: 1797, left: 1440, right: 1440,
            header: 851, footer: 992 }
        end

        def page_numbering(numbering)
          return unless numbering

          Uniword::Wordprocessingml::PageNumbering.new(
            fmt: numbering == :lower_letter ? "lowerLetter" : "decimal",
            start: numbering == :decimal_restart ? 1 : nil,
          )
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
