# frozen_string_literal: true

module Metanorma
  module Jis
    module Docx
      # Uniword assigns relationship IDs in the destination package. Style IDs
      # are also local to a package, so match them by both type and name.
      class HeaderFooterImporter
        def initialize(source, destination)
          @document = destination
          @parts = source.header_footer_parts.to_h { |part| [part.r_id, part] }
          @source_styles = styles_by_id(source)
          @destination_ids = styles_by_id(destination).invert
        end

        def apply(original, section)
          builder = Uniword::Builder::SectionBuilder.new(document: @document)
          refs = original.header_references + original.footer_references
          refs.each { |ref| import_part(builder, ref) }
          section.header_references = builder.model.header_references
          section.footer_references = builder.model.footer_references
        end

        private

        def styles_by_id(document)
          document.styles_configuration.styles.to_h do |style|
            [style.styleId, [style.type, style.name&.val]]
          end
        end

        def import_part(builder, ref)
          part = @parts.fetch(ref.r_id)
          builder.public_send(part.kind, type: ref.type) do |destination|
            part.content.paragraphs.each do |paragraph|
              destination << copy_paragraph(paragraph)
            end
            part.content.tables.each { |table| destination << table }
          end
        end

        # A source part may be referenced by several cover faces.
        def copy_paragraph(original)
          paragraph = original.class.from_xml(original.to_xml)
          remap_properties(paragraph.properties) if paragraph.properties
          paragraph.runs.each { |run| remap(run.properties&.style) }
          paragraph
        end

        def remap_properties(properties)
          Array(properties.style).each { |ref| remap(ref) }
          remap(properties.run_properties&.style)
        end

        def remap(reference)
          return unless reference

          key = @source_styles.fetch(reference.value)
          reference.value = @destination_ids.fetch(key) do
            raise Errors::UnknownStyleError,
                  "no #{key.first} style named #{key.last.inspect}"
          end
        end
      end
    end
  end
end
