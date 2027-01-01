# frozen_string_literal: true

module Metanorma
  module Jis
    module Docx
      module Renderers
        # JIS uses hanging paragraphs with explicit markers. Presentation
        # XML supplies a marker in fmt-name, semantic lists need a default.
        class UnorderedListRenderer
          include Base

          Paragraph = Metanorma::Document::Components::Paragraphs::ParagraphBlock

          def render(node)
            Array(node.listitem).each_with_index do |item, index|
              render_item(item, item.fmt_name || marker(node, index))
            end
            node.note.each { |note| registry.render(note) }
          end

          private

          def marker(_node, _index) = "・"

          # A nested list or note can itself contain indexed paragraphs.
          def render_item(item, label)
            doc << list_item(item.json_text, label) if item.paragraphs.empty?
            item_blocks(item).each do |block|
              if block.instance_of?(Paragraph)
                doc << list_item(block, label)
                label = nil
              else
                registry.render(block)
              end
            end
          end

          def item_blocks(item)
            item.element_order ? item.each_mixed_content : item.paragraphs
          end

          def list_item(item, marker)
            content = marker ? [marker, " ", item] : item
            paragraph(content, :list_paragraph)
              .indent(left: 720, hanging: marker ? 364 : 0)
          end
        end

        class OrderedListRenderer < UnorderedListRenderer
          private

          def marker(node, index)
            "#{(node.start || 1).to_i + index}."
          end
        end
      end
    end
  end
end
