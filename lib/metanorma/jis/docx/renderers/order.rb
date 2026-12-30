# frozen_string_literal: true

module Metanorma
  module Jis
    module Docx
      module Renderers
        # JIS lists use explicit markers and hanging indents. Presentation
        # XML supplies a marker in fmt-name, semantic lists need a default.
        # The typed list model has no parent links, so carry depth through
        # recursion.
        class ListRenderer
          include Base

          LEFT_INDENTS = [720, 1080, 1440, 1800].freeze # twips
          Lists = Metanorma::Document::Components::Lists
          Paragraph = Metanorma::Document::Components::Paragraphs::ParagraphBlock
          FmtName = Metanorma::Document::Components::Inline::FmtNameElement

          def render(node, depth = 0)
            Array(node.listitem).each_with_index do |item, index|
              render_item(item, marker(item, index), depth)
            end
          end

          private

          def marker(item, index)
            label = Metanorma::Document::PlainText.call(item.fmt_name)
            label.empty? ? default_marker(index) : label
          end

          def render_item(item, label, depth)
            parts = item_parts(item)
            # Empty items and items starting with a sublist need a marker.
            parts.unshift([]) if parts.empty? || parts.first.is_a?(Lists::List)
            parts.each_with_index do |part, index|
              render_part(part, index.zero? ? label : nil, depth)
            end
          end

          # Keep adjacent inline runs together but give each paragraph and
          # nested list its own position in the sequence.
          def item_parts(item)
            chunks = item.each_mixed_content.chunk { |child| part_type(child) }
            chunks.filter_map do |kind, runs|
              next if runs.all?(/\A\s*\z/)

              kind == :inline ? runs : runs.first
            end
          end

          def part_type(child)
            # The marker already supplies the formatted list label.
            return if child.is_a?(FmtName)

            case child
            when Paragraph, Lists::OrderedList, Lists::UnorderedList
              :_alone
            else
              :inline
            end
          end

          def render_part(part, label, depth)
            case part
            when Lists::OrderedList
              OrderedListRenderer.new(doc: doc, resolver: resolver)
                .render(part, depth + 1)
            when Lists::UnorderedList
              UnorderedListRenderer.new(doc: doc, resolver: resolver)
                .render(part, depth + 1)
            else
              render_paragraph(part, label, depth)
            end
          end

          def render_paragraph(part, label, depth)
            para = list_paragraph(label, depth)
            if part.is_a?(Array)
              inline_renderer.render_mixed(part, para)
            else
              inline_renderer.render(part, para)
            end
            doc << para
          end

          def list_paragraph(label, depth)
            para = Uniword::Builder::ParagraphBuilder.new
            key = label ? :list_paragraph : :list_continue1
            para.style = resolver.paragraph_style(key)
            left = LEFT_INDENTS.fetch(depth, LEFT_INDENTS.last)
            para.indent(left: left, hanging: label ? 364 : 0)
            para << build_run("#{label} ") if label
            para
          end

          def inline_renderer
            @inline_renderer ||= InlineRenderer.new(resolver)
          end
        end

        class OrderedListRenderer < ListRenderer
          private

          def default_marker(index) = "#{index + 1}."
        end

        class UnorderedListRenderer < ListRenderer
          private

          def default_marker(_index) = "・"
        end
      end
    end
  end
end
