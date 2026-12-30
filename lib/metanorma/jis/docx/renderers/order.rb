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
            style = resolver.paragraph_style(:list_paragraph)
            Array(node.listitem).each_with_index do |item, index|
              text = "#{marker(item, index)} #{item_text(item)}"
              para = build_paragraph(text, style: style)
              para.indent(left: 720, hanging: 364)
              doc << para
            end
          end

          private

          def marker(item, index)
            label = Metanorma::Document::PlainText.call(item.fmt_name)
            label.empty? ? default_marker(index) : label
          end

          def default_marker(_index) = "・"

          def item_text(item)
            return item.json_text if Array(item.paragraphs).empty?

            Metanorma::Document::PlainText.call(item.paragraphs)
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
