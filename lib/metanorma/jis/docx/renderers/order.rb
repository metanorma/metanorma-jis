# frozen_string_literal: true

module Metanorma
  module Jis
    module Docx
      module Renderers
        # JIS uses hanging paragraphs with explicit markers. Presentation
        # XML supplies a marker in fmt-name, semantic lists need a default.
        class UnorderedListRenderer
          include Base

          def render(node)
            Array(node.listitem).each_with_index do |item, index|
              label = item.fmt_name || marker(node, index)
              item_content(item).each_with_index do |content, line|
                doc << build_list_item(content, line.zero? ? label : nil)
              end
            end
          end

          private

          def marker(_node, _index) = "・"

          # An item without paragraphs still carries its text.
          def item_content(item)
            return [item.json_text] if Array(item.paragraphs).empty?

            item.paragraphs
          end

          def build_list_item(item, marker)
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
