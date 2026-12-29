# frozen_string_literal: true

module Metanorma
  module Jis
    module Docx
      module Renderers
        # Renders a paragraph block. Walks the paragraph's mixed content
        # via InlineRenderer, producing one ParagraphBuilder with one or
        # more RunBuilders (bold/italic/sub/sup/links).
        class ParagraphRenderer
          include Base

          ROLE_STYLES = {
            "noindent" => :body_text_noindent,
            "no-indent" => :body_text_noindent,
            "group-heading" => :group_heading,
            "spacer" => :layout_spacer,
            "layout-spacer" => :layout_spacer,
          }.freeze

          def render(node)
            key = style_key(node)
            doc.paragraph do |para|
              para.style = resolver.paragraph_style(key)
              if key == :layout_spacer && blank_paragraph?(node)
                # Keep the blank line through JDT's empty-paragraph cleanup.
                para << "\u00A0"
              else
                inline_renderer.render(node, para)
              end
            end
          end

          private

          def blank_paragraph?(node)
            Array(node.text).join.match?(/\A[[:space:]]*\z/) &&
              node.each_mixed_content.all?(String)
          end

          def style_key(node)
            ROLE_STYLES[node.type_attr] ||
              ROLE_STYLES.fetch(node.class_attr, :body_text)
          end

          def inline_renderer
            @inline_renderer ||= InlineRenderer.new(resolver)
          end
        end
      end
    end
  end
end
