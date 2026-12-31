# frozen_string_literal: true

module Metanorma
  module Jis
    module Docx
      module Renderers
        # JIS uses hanging paragraphs with explicit markers. Presentation
        # XML supplies a marker in fmt-name, semantic lists need a default.
        class UnorderedListRenderer
          include Base

          def render(node, depth = 1)
            Array(node.listitem).each_with_index do |item, index|
              render_item(item, item.fmt_name || marker(node, index), depth)
            end
          end

          private

          def render_item(item, label, depth)
            item_content(item).each_with_index do |content, line|
              doc << build_list_item(content, line.zero? ? label : nil, depth)
            end
            Array(item.unordered_lists).each { |list| render(list, depth + 1) }
          end

          def marker(_node, _index) = "・"

          # Generated index entries mix text and formatted cross-references
          # directly in the item. The marker and subentries render separately.
          def item_content(item)
            return item.paragraphs unless Array(item.paragraphs).empty?
            return [item.json_text] unless item.element_order

            children = item.each_mixed_content.to_a
            [children - [item.fmt_name] - Array(item.unordered_lists)]
          end

          def build_list_item(item, marker, depth)
            content = marker ? [marker, " ", item] : item
            paragraph(content, :list_paragraph)
              .indent(left: 720 * depth, hanging: marker ? 364 : 0)
          end
        end

        class OrderedListRenderer < UnorderedListRenderer
          OrderedList = Metanorma::Document::Components::Lists::OrderedList

          private

          def marker(node, index)
            return super unless node.is_a?(OrderedList)

            "#{(node.start || 1).to_i + index}."
          end
        end
      end
    end
  end
end
