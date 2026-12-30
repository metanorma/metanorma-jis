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
            clauses = child_clauses(node)
            child_blocks(node).each do |block|
              # Recurse here for nested clauses: the registry has no depth.
              # Block renderers append their own output to the document.
              nested = clauses.any? { |clause| clause.equal?(block) }
              nested ? render(block, level + 1) : registry.render(block)
            end
          end

          def child_blocks(node)
            mapping = node.class.mappings_for(:xml, node.lutaml_register)
              .elements.to_h { |rule| [rule.name, rule.to] }
            order = Array(node.element_order)
            # Programmatically built clauses have no source order to follow.
            return unordered_blocks(node, mapping) if order.empty?

            ordered_blocks(node, order, mapping)
          end

          def child_clauses(node) = Array(node.clause)

          def unordered_blocks(node, mapping)
            mapping.values.uniq.flat_map do |attr|
              Array(node.public_send(attr))
            end
          end

          def ordered_blocks(node, order, mapping)
            indices = Hash.new(0)
            order.filter_map do |element|
              next unless element.element?

              attr = mapping[element.name]
              next unless attr

              index = indices[attr]
              indices[attr] += 1
              Array(node.public_send(attr))[index]
            end
          end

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
