# frozen_string_literal: true

module Metanorma
  module Jis
    module Docx
      module Renderers
        # JIS lists use hanging indents and manual markers.
        class UnorderedListRenderer
          include Base

          def render(node, depth: 1)
            Array(node.listitem).each_with_index do |item, index|
              lists, label = item.each_mixed_content.partition do |child|
                nested_renderer(child)
              end
              # The manual marker replaces the presentation XML label.
              label.delete(item.fmt_name)
              render_item(label, marker(index), depth)
              lists.each { |list| render_nested_list(list, depth + 1) }
            end
          end

          private

          def marker(_index) = "・"

          def render_item(label, marker, depth)
            text = Metanorma::Document::PlainText.call(label)
            style = resolver.lookup(:body_text) || "af"
            para = build_paragraph("#{marker} #{text}", style: style)
            para.indent(left: 360 * (1 + [depth, 4].min), hanging: 364)
            doc << para
          end

          def render_nested_list(list, depth)
            renderer = nested_renderer(list).new(doc: doc, resolver: resolver)
            renderer.render(list, depth: depth)
          end

          def nested_renderer(child)
            case child
            when Metanorma::Document::Components::Lists::OrderedList
              OrderedListRenderer
            when Metanorma::Document::Components::Lists::UnorderedList
              UnorderedListRenderer
            end
          end
        end

        # Numbered items use the same layout as bulleted items.
        class OrderedListRenderer < UnorderedListRenderer
          private

          def marker(index) = "#{index + 1}."
        end
      end
    end
  end
end
