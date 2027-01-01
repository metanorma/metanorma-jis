# frozen_string_literal: true

require "uniword"

module Metanorma
  module Jis
    module Docx
      # Word stores each section's properties at its end. A paragraph's
      # sectPr closes the preceding content, and the body's sectPr describes
      # the final section.
      class SectionManager
        ORIENTATIONS = %i[portrait landscape].freeze
        Wml = Uniword::Wordprocessingml

        # Uniword's Columns maps "separate", while Word uses w:sep.
        class IndexColumns < Wml::Columns
          attribute :sep, :integer

          xml do
            element "cols"
            map_attribute "sep", to: :sep
          end
        end

        PAGE_WIDTH_A4 = 11_906
        PAGE_HEIGHT_A4 = 16_838
        PAGE_MARGINS = {
          # JDT2023/ひな形/A4縦 blanks and data/jis/template.docx, in twips.
          portrait: { top: 1644, bottom: 1588, left: 1247, right: 1247,
                      header: 907, footer: 1134, gutter: 0 },
          # JDT2023/ひな形/A4横/A4横白紙ひな形.docx page setup, in twips.
          landscape: { top: 1247, bottom: 1247, left: 1588, right: 1644,
                       header: 0, footer: 0, gutter: 0 },
        }.freeze

        def initialize(doc, cover: nil)
          @doc = doc
          @cover = cover
          body = doc.model.body
          @template = body.section_properties
          @preface = body.paragraphs.lazy.filter_map do |paragraph|
            paragraph.properties&.section_properties
          end.first || @template
          @parts = SectionParts.new(doc.model, cover)
        end

        def start(layout)
          append_break(@current) if @current
          @standalone_body = layout == :body && !@current && !@cover
          @current = properties(layout)
          @orientation = nil
        end

        # Each JDT alphabet opens on a new page. Its entries continue on
        # that page in two columns, inheriting the running heads and folios.
        def index_heading
          return unless @current.columns.num == 2

          append_break(@current)
          @current = copy(@index_opening)
          @current.page_numbering = nil
        end

        def index_entries
          @index_opening = @current
          append_break(@current)
          @current = copy(@index_opening)
          @current.type = Wml::SectionType.new(value: "continuous")
          @current.page_numbering = nil
          @current.title_pg = nil
          @current.columns = IndexColumns.new(num: 2, sep: 1, space: 0)
        end

        def page_break(orientation)
          target = orientation&.to_sym
          return @doc.page_break unless ORIENTATIONS.include?(target)
          return @doc.page_break if target == (@orientation || :portrait)

          close_before_rotation
          @current = oriented_properties(target, @current)
          # A rotation continues the same content past its opening page.
          @current.title_pg = nil
          @orientation = target
        end

        def finish
          @doc.model.body.section_properties = @current if @current
          @parts.fill_headers
        end

        def insert_section_break(layout)
          return append_break(cover_break_properties) if layout == :cover

          section = properties(layout)
          append_break(section) if section
        end

        private

        # Direct callers can close a single cover. The adapter's four cover
        # faces already include their breaks in CoverRenderer.
        def cover_break_properties
          props = oriented_properties(:portrait)
          props.header_references.clear
          props.footer_references.clear
          props.page_margins = Wml::PageMargins.new(
            top: 1797, bottom: 1797, left: 1440, right: 1440,
            header: 851, footer: 992
          )
          props
        end

        # A standalone landscape document uses the continuous JDT A4 blank.
        # After front matter, retain the body's odd-page start and restart.
        def close_before_rotation
          if @standalone_body || !@current
            @current = oriented_properties(:portrait)
            @standalone_body = false
          end
          append_break(@current)
        end

        def append_break(section)
          para = Uniword::Builder::ParagraphBuilder.new
          para.model.properties = Wml::ParagraphProperties.new(
            section_properties: section,
          )
          @doc << para
        end

        def properties(layout)
          case layout
          when *ORIENTATIONS then oriented_properties(layout)
          when :preface, :front_matter then numbered(copy(@preface))
          when :body then numbered(copy(@template))
          when :commentary, :index then numbered(@parts.load(layout))
          end
        end

        # The two sections of JDT_本文 use decimal page numbers. Start each
        # sequence at one even when a separate cover precedes the preface.
        def numbered(props)
          props.page_numbering = Wml::PageNumbering.new(fmt: "decimal",
                                                        start: 1)
          props.element_order = nil
          props
        end

        def oriented_properties(orientation, source = @template)
          props = copy(source)
          props.type = nil
          props.page_numbering = nil
          props.page_size = page_size(orientation)
          margins = PAGE_MARGINS.fetch(orientation)
          props.page_margins = Wml::PageMargins.new(**margins)
          props
        end

        def page_size(layout)
          dimensions = [PAGE_WIDTH_A4, PAGE_HEIGHT_A4]
          dimensions.reverse! if layout == :landscape
          Wml::PageSize.new(
            width: dimensions.first, height: dimensions.last,
            orientation: layout.to_s
          )
        end

        def copy(source)
          return Wml::SectionProperties.new unless source

          Wml::SectionProperties.from_xml(source.to_xml)
        end
      end
    end
  end
end
