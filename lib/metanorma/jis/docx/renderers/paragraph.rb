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

          # p@type values with a JDT style of their own.
          TYPE_STYLE_KEYS = {
            "noindent" => :body_text_noindent,
            "floating-title" => :group_heading,
          }.freeze

          def render(node)
            para = Uniword::Builder::ParagraphBuilder.new
            apply_style(para, node)
            render_inline(node, para)
            doc << para
          end

          private

          def apply_style(para, node)
            key = TYPE_STYLE_KEYS.fetch(node.type_attr, :body_text)
            para.style = resolver.lookup(key)
          end

          def render_inline(node, para)
            inline_renderer.render(node, para)
          end

          def inline_renderer
            @inline_renderer ||= InlineRenderer.new(resolver)
          end
        end
      end
    end
  end
end
