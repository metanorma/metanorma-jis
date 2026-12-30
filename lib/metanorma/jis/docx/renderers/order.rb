# frozen_string_literal: true

module Metanorma
  module Jis
    module Docx
      module Renderers
        # JIS uses hanging paragraphs with explicit markers. Presentation
        # XML supplies a marker in fmt-name, semantic lists need a default.
        class UnorderedListRenderer
          include Base

          def render(node, depth: 1)
            Array(node.listitem).each_with_index do |item, index|
              lists, content = item.each_mixed_content.partition do |child|
                nested_renderer(child)
              end
              # The marker is emitted separately from the item content.
              content.delete(item.fmt_name)
              render_item(content, marker(item, index), depth)
              lists.each { |list| render_nested_list(list, depth + 1) }
            end
          end

          private

          def marker(item, index)
            label = Metanorma::Document::PlainText.call(item.fmt_name)
            label.empty? ? default_marker(index) : label
          end

          def default_marker(_index) = "・"

          def render_item(content, marker, depth)
            text = Metanorma::Document::PlainText.call(content)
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

        class OrderedListRenderer < UnorderedListRenderer
          private

          def default_marker(index) = "#{index + 1}."
        end
      end
    end
  end
end
