# frozen_string_literal: true

module Metanorma
  module Jis
    module Docx
      # Word stores each section's properties at its end. A paragraph's
      # sectPr closes the preceding content, and the body's sectPr describes
      # the final section.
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
          @template = doc.model.body.section_properties
        end

        def page_break(orientation)
          current = @orientation || :portrait
          target = orientation&.to_sym
          return @doc.page_break unless %i[portrait landscape].include?(target)
          return @doc.page_break if target == current

          insert_section_break(current)
          @orientation = target
        end

        def finish
          return unless @orientation

          layout = SECTION_LAYOUTS.fetch(@orientation)
          @doc.model.body.section_properties = build_sect_pr(layout)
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
          return props unless @template

          copy = Uniword::Wordprocessingml::SectionProperties.from_xml(@template.to_xml)
          TEMPLATE_PROPERTIES.each do |name|
            props.public_send("#{name}=", copy.public_send(name))
          end
          props
        end
      end
    end
  end
end
