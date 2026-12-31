# frozen_string_literal: true

require_relative "header_footer_importer"

module Metanorma
  module Jis
    module Docx
      # Word stores each section's properties at its end. A paragraph's
      # sectPr closes the preceding content, and the body's sectPr describes
      # the final section.
      class SectionManager
        NUMBERING = {
          cover: nil, front_matter: :lower_letter, body: :decimal,
          commentary: :decimal_restart, index: nil
        }.freeze
        ORIENTATIONS = %i[portrait landscape].freeze

        def initialize(doc)
          @doc = doc
          @template = doc.model.body.section_properties
          @front_matter = first_section(doc.model)
        end

        def start_part(layout, source = nil)
          insert_section_break(@layout) if @layout
          @layout = layout
          @orientation = nil
          @part = if source
                    import_section(source)
                  elsif layout == :front_matter
                    @front_matter
                  else
                    @template
                  end
        end

        # The cover layout holds one section per face, in the same order as the
        # routed cover template. Its page setup stands. Only the running matter,
        # which is local to the template's package, has to be imported.
        def furnish_cover(source)
          faces = paragraph_sections(@doc.model)
          importer = HeaderFooterImporter.new(source, @doc.model)
          faces.zip(all_sections(source)) do |face, original|
            face.element_order = nil
            importer.apply(original, face)
            face.title_pg = original.title_pg
          end
        end

        def page_break(orientation)
          current = @orientation || :portrait
          target = orientation&.to_sym
          return @doc.page_break unless ORIENTATIONS.include?(target)
          return @doc.page_break if target == current

          insert_section_break(current)
          @orientation = target
        end

        def finish
          return unless @layout || @orientation

          @doc.model.body.section_properties = properties(@layout, @orientation)
        end

        def insert_section_break(layout)
          if ORIENTATIONS.include?(layout)
            append_break(properties(@layout, layout))
          elsif NUMBERING.key?(layout)
            append_break(properties(layout, @orientation))
          end
        end

        private

        # Cover and index templates contain further sample sections. Their
        # opening section carries the running matter for the part. The body
        # template starts with the preface and ends with the main text.
        def first_section(source) = all_sections(source).first

        def all_sections(source)
          [*paragraph_sections(source), source.body.section_properties].compact
        end

        def paragraph_sections(source)
          source.body.paragraphs.filter_map do |paragraph|
            paragraph.properties&.section_properties
          end
        end

        def import_section(source)
          original = first_section(source)
          section = copy_section(original)
          HeaderFooterImporter.new(source, @doc.model).apply(original, section)
          section
        end

        def append_break(section)
          para = Uniword::Builder::ParagraphBuilder.new
          para.model.properties = Uniword::Wordprocessingml::ParagraphProperties.new(
            section_properties: section,
          )
          @doc << para
        end

        def copy_section(template)
          klass = Uniword::Wordprocessingml::SectionProperties
          template ? klass.from_xml(template.to_xml) : klass.new
        end

        def properties(layout, orientation)
          props = copy_section(@part || @template)
          props.element_order = nil
          props.page_numbering = page_numbering(NUMBERING[layout],
                                                props.page_numbering)
          continue_part(props) if @orientation
          orient(props, orientation) if orientation && props.page_size
          props
        end

        # @orientation is set only after closing the part's opening section.
        # A layout change continues the part without another first or odd page.
        def continue_part(props)
          props.page_numbering&.start = nil
          props.title_pg = nil
          props.type = nil
        end

        def orient(props, orientation)
          size = props.page_size
          size.orientation = orientation.to_s
          return unless orientation == :landscape

          size.width, size.height = size.height, size.width
          rotate_margins(props.page_margins) if props.page_margins
        end

        def rotate_margins(margins)
          margins.top, margins.right, margins.bottom, margins.left =
            margins.left, margins.top, margins.right, margins.bottom
          margins.header = margins.footer = 0
        end

        def page_numbering(numbering, original)
          return unless numbering

          page = original || Uniword::Wordprocessingml::PageNumbering.new
          page.fmt = numbering == :lower_letter ? "lowerLetter" : "decimal"
          page.start = 1 if numbering == :decimal_restart
          page.start = nil if numbering == :lower_letter
          page
        end
      end
    end
  end
end
