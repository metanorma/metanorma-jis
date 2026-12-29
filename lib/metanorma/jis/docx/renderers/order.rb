# frozen_string_literal: true

module Metanorma
  module Jis
    module Docx
      module Renderers
        # Renders an OrderedList or UnorderedList as JIS-style flattened
        # paragraphs with hanging tabs. JIS convention: lists are NOT
        # rendered as Word <w:numPr> lists, but as indented paragraphs
        # with manual markers. Mirrors the previous Html2Doc::Jis behavior.
        class UnorderedListRenderer
          include Base

          def render(node)
            node.listitem.each_with_index do |item, index|
              label = item.fmt_name || marker(node, index)
              item.paragraphs.each_with_index do |p, line|
                doc << build_list_item(p, line.zero? ? label : nil)
              end
            end
          end

          private

          def marker(_node, _index) = "・"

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
