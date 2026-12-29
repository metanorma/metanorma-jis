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

          def render(node, level = 1)
            render_title(node, level)
            render_children(node, level)
          end

          def render_title(node, level)
            title_text = extract_title(node)
            return if title_text.nil? || title_text.empty?

            doc << build_paragraph(title_text, style: heading_style_id(level))
          end

          def render_children(node, level)
            registry = Registry.new(doc: doc, resolver: resolver)
            child_blocks(node).each { |block| registry.render(block) }
            child_clauses(node).each { |clause| render(clause, level + 1) }
          end

          def child_blocks(node)
            blocks = []
            blocks.concat(Array(node.paragraphs))
            blocks.concat(Array(node.unordered_lists))
            blocks.concat(Array(node.ordered_lists))
            blocks.concat(Array(node.tables))
            blocks.concat(Array(node.figures))
            blocks.concat(Array(node.formulas))
            blocks.concat(Array(node.examples))
            blocks.concat(Array(node.notes))
            blocks.concat(Array(node.admonitions))
            blocks.concat(Array(node.sourcecode_blocks))
            blocks.concat(Array(node.quote_blocks))
            blocks.concat(Array(node.definition_lists))
            blocks
          end

          def child_clauses(node) = Array(node.clause)

          def extract_title(node)
            fmt_title = node.fmt_title
            return Array(fmt_title.text).join if fmt_title

            title = node.title
            title ? Array(title.text).join : nil
          end

          def heading_style_id(level)
            resolver.paragraph_style("heading#{[level, 9].min}")
          end
        end

        # JisAnnexSection reuses ClauseRenderer logic but uses
        # the annex heading style for top-level annexes.
        class AnnexRenderer < ClauseRenderer
          def heading_style_id(level)
            return resolver.paragraph_style(:annex) if level == 1
            return resolver.paragraph_style(:annex_clause1) if level == 2

            super(level - 1)
          end
        end
      end
    end
  end
end
