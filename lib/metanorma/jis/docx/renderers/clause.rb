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
            child_blocks(node).each do |block|
              rendered = registry.render(block)
              doc << rendered if rendered.is_a?(Uniword::Builder::ParagraphBuilder)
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
