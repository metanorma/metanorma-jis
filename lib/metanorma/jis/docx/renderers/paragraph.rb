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
          }.freeze

          # Lists and definitions can prepend their label to the paragraph.
          def render(node)
            para = Uniword::Builder::ParagraphBuilder.new
            para.style = resolver.paragraph_style(style_key(node))
            yield para if block_given?
            inline_renderer.render(node, para)
            doc << para
            para
          end

          private

          def style_key(node)
            ROLE_STYLES[node&.type_attr] ||
              ROLE_STYLES.fetch(node&.class_attr, :body_text)
          end

          def inline_renderer
            @inline_renderer ||= InlineRenderer.new(resolver)
          end
        end
      end
    end
  end
end
