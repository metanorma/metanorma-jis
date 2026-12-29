# frozen_string_literal: true

module Metanorma
  module Jis
    module Docx
      module Renderers
        # Renders a clause (JisClauseSection or IsoClauseSection).
        # Emits the clause title as a heading, then walks child blocks
        # via the Registry.
        class ClauseRenderer
          include Base
          def render(node)
            render_title(node)
            render_children(node)
          end
          def render_title(node)
            title_text = extract_title(node)
            return if title_text.nil? || title_text.empty?
            style = heading_style_id(clause_level(node))
            doc << build_paragraph(title_text, style: style)
          end

          def render_children(node)
            registry = Registry.new(doc: doc, resolver: resolver)
            node.blocks.each { |block| registry.render(block) }
          end

          def extract_title(node)
            fmt_title = node.fmt_title
            return Array(fmt_title.text).join if fmt_title
            title = node.title
            title ? Array(title.text).join : nil
          end
          def clause_level(_node) = 1
          def heading_style_id(level) = resolver.lookup("heading#{level}".to_sym) || "afffff4"
        end

        # JisAnnexSection reuses ClauseRenderer logic but uses
        # the annex heading style for top-level annexes.
        class AnnexRenderer < ClauseRenderer
          def heading_style_id(level)
            return resolver.lookup(:annex) || "ae" if level == 1
            super
          end
        end
      end
    end
  end
end
