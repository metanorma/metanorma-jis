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

          def render(node, depth = 1)
            Array(node.listitem).each_with_index do |item, idx|
              render_item(item, marker(idx), depth)
            end
          end

          private

          def marker(_idx) = "・"

          # The item's blocks in document order; the marker goes on the first
          # paragraph, or on the item's own text when it has none.
          def render_item(item, marker, depth)
            prefix = "#{marker} "
            render_label(item, prefix, depth) if Array(item.paragraphs).empty?
            item.each_mixed_content do |child|
              next render_block(child, depth) unless paragraph?(child)

              paragraph_renderer.render(child) do |para|
                apply_indent(para, depth)
                para << build_run(prefix) if prefix
              end
              prefix = nil
            end
          end

          def render_label(item, prefix, depth)
            para = build_paragraph(prefix, style: body_style_id)
            apply_indent(para, depth)
            InlineRenderer.new(resolver).render(item, para)
            doc << para
          end

          def render_block(block, depth)
            case block
            when Metanorma::Document::Components::Lists::OrderedList
              OrderedListRenderer.new(doc: doc, resolver: resolver)
                .render(block, depth + 1)
            when Metanorma::Document::Components::Lists::UnorderedList
              render_nested(block, depth + 1)
            else
              child_registry.render(block)
            end
          end

          def render_nested(list, depth)
            UnorderedListRenderer.new(doc: doc, resolver: resolver)
              .render(list, depth)
          end

          def apply_indent(para, depth)
            indent_cm = { 1 => 1.27, 2 => 1.91, 3 => 2.54, 4 => 3.18 }[depth] || 3.18
            para.indent(left: (indent_cm * 567).to_i, hanging: 364)
          end
        end

        class OrderedListRenderer < UnorderedListRenderer
          private

          def marker(idx) = "#{idx + 1}."
        end
      end
    end
  end
end
