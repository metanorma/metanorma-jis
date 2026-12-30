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
              children = item.each_mixed_content.reject do |child|
                child.equal?(item.fmt_name)
              end
              render_item(children, marker(item, index), depth)
            end
          end

          private

          def marker(item, index)
            label = Metanorma::Document::PlainText.call(item.fmt_name)
            label.empty? ? default_marker(index) : label
          end

          def default_marker(_index) = "・"

          def render_item(children, marker, depth)
            content = []
            children.each do |child|
              renderer = nested_renderer(child)
              next content << child unless renderer

              render_paragraph(content, marker, depth)
              marker = nil
              content.clear
              renderer.render(child, depth: depth + 1)
            end
            render_paragraph(content, marker, depth)
          end

          def render_paragraph(content, marker, depth)
            text = Metanorma::Document::PlainText.call(content)
            return if !marker && text.empty?

            text = "#{marker} #{text}" if marker
            style = resolver.paragraph_style(:list_paragraph)
            para = build_paragraph(text, style: style)
            left = 360 * (1 + [depth, 4].min)
            para.indent(left: left, hanging: marker ? 364 : 0)
            doc << para
          end

          def nested_renderer(child)
            case child
            when Metanorma::Document::Components::Lists::OrderedList
              OrderedListRenderer.new(doc: doc, resolver: resolver)
            when Metanorma::Document::Components::Lists::UnorderedList
              UnorderedListRenderer.new(doc: doc, resolver: resolver)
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
