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
              label = item.fmt_name || marker(node, index)
              render_item(item, label, depth)
            end
          end

          private

          def marker(_node, _index) = "・"

          def render_item(item, label, depth)
            item_lines(item).each do |line|
              renderer = nested_renderer(line)
              if renderer
                doc << build_list_item([], label, depth) if label
                renderer.render(line, depth: depth + 1)
              else
                doc << build_list_item(line, label, depth)
              end
              label = nil
            end
          end

          # One entry per Word paragraph or nested list, in document order.
          # An item without paragraphs still carries its text.
          def item_lines(item)
            lines = []
            inline = []
            item_children(item).each do |child|
              next inline << child unless own_line?(child)

              append_block(lines, inline, child)
            end
            flush_inline(lines, inline)
            lines.empty? ? [[item.json_text, *inline]] : lines
          end

          def own_line?(child)
            nested_renderer(child) || paragraph_block?(child)
          end

          def append_block(lines, inline, child)
            if nested_renderer(child)
              flush_inline(lines, inline)
              lines << child
            else
              flush_inline(lines, inline) if visible?(inline)
              # Only bookmarks remain here; drop the XML indentation.
              lines << [*inline.slice!(0..).grep_v(String), child]
            end
          end

          def item_children(item)
            return Array(item.paragraphs) unless item.element_order

            item.each_mixed_content.reject do |child|
              child.equal?(item.fmt_name)
            end
          end

          def paragraph_block?(child)
            child.is_a?(
              Metanorma::Document::Components::Paragraphs::ParagraphBlock,
            )
          end

          # Whitespace and bookmarks alone do not make a line of their own.
          def flush_inline(lines, inline)
            if visible?(inline)
              lines << inline.slice!(0..)
            elsif lines.last.is_a?(Array)
              lines.last.concat(inline.slice!(0..).grep_v(String))
            end
          end

          def visible?(inline)
            inline.any? do |child|
              case child
              when Metanorma::Document::Components::IdElements::Bookmark
                false
              when String then !child.strip.empty?
              else true
              end
            end
          end

          def build_list_item(line, label, depth)
            content = label ? [label, " ", line] : line
            left = 360 * (1 + [depth, 4].min)
            paragraph(content, :list_paragraph)
              .indent(left: left, hanging: label ? 364 : 0)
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

          def marker(node, index)
            "#{(node.start || 1).to_i + index}."
          end
        end
      end
    end
  end
end
