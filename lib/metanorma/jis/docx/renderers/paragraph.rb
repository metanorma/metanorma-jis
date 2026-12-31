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

          # p@type and p@class values with a JDT style of their own.
          ROLE_STYLES = {
            "noindent" => :body_text_noindent,
            "no-indent" => :body_text_noindent,
            "group-heading" => :group_heading,
            "floating-title" => :group_heading,
            "spacer" => :layout_spacer,
            "layout-spacer" => :layout_spacer,
          }.freeze

          def render(node, default_style: :body_text)
            key = style_key(node, default_style)
            doc.paragraph do |para|
              para.style = resolver.paragraph_style(key)
              inline_renderer.render(node, para)
              protect_spacer(para) if key == :layout_spacer
            end
          end

          private

          def protect_spacer(para)
            return if para.model.text.match?(/[^[:space:]]/)

            # Replace blank runs while retaining bookmarks and their order.
            para.model.runs.clear
            para.model.element_order&.delete_if { |entry| entry.name == "r" }
            para << "\u00A0"
          end

          def style_key(node, default_style)
            ROLE_STYLES[node.type_attr] ||
              ROLE_STYLES.fetch(node.class_attr, default_style)
          end

          def inline_renderer
            @inline_renderer ||= InlineRenderer.new(resolver)
          end
        end
      end
    end
  end
end
