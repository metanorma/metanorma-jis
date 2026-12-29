# frozen_string_literal: true

module Metanorma
  module Jis
    module Docx
      module Renderers
        # JIS lists use explicit markers and hanging indents. The typed
        # list model has no parent links, so carry depth through recursion.
        class ListRenderer
          include Base

          LEFT_INDENTS = [720, 1080, 1440, 1800].freeze # twips

          def render(node, depth = 0)
            Array(node.listitem).each_with_index do |item, index|
              render_item(item, marker(index), depth)
              render_nested_lists(item, depth + 1)
            end
          end

          private

          def render_item(item, label, depth)
            paragraphs = Array(item.paragraphs)
            paragraphs = [item] if paragraphs.empty?
            paragraphs.each_with_index do |content, index|
              para = list_paragraph(index.zero? ? label : nil, depth)
              inline_renderer.render(content, para)
              doc << para
            end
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

          def render_nested_lists(item, depth)
            item.each_mixed_content do |child|
              case child
              when Metanorma::Document::Components::Lists::OrderedList
                OrderedListRenderer.new(doc: doc, resolver: resolver)
                  .render(child, depth)
              when Metanorma::Document::Components::Lists::UnorderedList
                UnorderedListRenderer.new(doc: doc, resolver: resolver)
                  .render(child, depth)
              end
            end
          end
        end

        class OrderedListRenderer < ListRenderer
          private

          def marker(index) = "#{index + 1}."
        end

        class UnorderedListRenderer < ListRenderer
          private

          def marker(_index) = "・"
        end
      end
    end
  end
end
