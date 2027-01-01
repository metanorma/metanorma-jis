# frozen_string_literal: true

module Metanorma
  module Jis
    module Docx
      module Renderers
        # Section renderers. Each handles one section model type and
        # dispatches its child blocks through the document's registry.

        class SectionsContainerRenderer < ClauseRenderer
          CHILDREN = { "clause" => :clause,
                       "references" => :references }.freeze

          def render(node)
            order = Array(node.element_order)
            blocks = if order.empty?
                       unordered_blocks(node, CHILDREN)
                     else
                       ordered_blocks(node, order, CHILDREN)
                     end
            blocks.each { |block| registry.render(block) }
          end
        end

        # Alias for SectionsContainer (some metanorma-document versions
        # name it differently).
        SectionsRenderer = SectionsContainerRenderer

        class ReferencesRenderer
          include Base

          def render(node)
            return if hidden?(node)

            title = build_paragraph("引用規格", style: bibliography_style_id)
            doc << title
            style = identifier_style(node)
            items = node.respond_to?(:bibitem) ? node.bibitem : node.references
            Array(items).each do |bib|
              render_entry(bib, style) unless hidden?(bib)
            end
          end

          private

          def bibliography_style_id = resolver.lookup(:bibliography) || "aff1"
          def biblio_entry_style_id = resolver.lookup(:biblio_entry) || "af"

          def hidden?(node)
            node.respond_to?(:hidden) && node.hidden
          end

          def identifier_style(node)
            normative = node.respond_to?(:normative) && node.normative
            key = normative.to_s == "true" ? :standard_number : :emphasis
            resolver.lookup(key)
          end

          def standard_identifier(bib)
            identifiers = Array(bib.docidentifier).reject do |item|
              presentation_identifier?(item)
            end
            identifiers.find do |item|
              item.respond_to?(:primary) && item.primary
            end || identifiers.first
          end

          def presentation_identifier?(item)
            (item.respond_to?(:scope) && item.scope == "biblio-tag") ||
              (item.respond_to?(:type) && item.type == "metanorma-ordinal")
          end

          def render_number(para, bib, style)
            item = standard_identifier(bib)
            text = item.respond_to?(:id) ? item.id : item
            return if text.to_s.strip.empty?

            number = build_run(text)
            number.character_style(style) if style
            para << number
            para << "　"
          end

          def reference_text(bib)
            titles = Array(bib.title)
            language = registry.language || "ja"
            title = Model::Cover::Title.for_language(titles, language) ||
              Model::Cover::Title.for_language(titles, nil) || titles.first
            Metanorma::Document::PlainText.call(title || bib.formatted_ref)
          end

          def render_entry(bib, style)
            doc.paragraph do |para|
              para.style = biblio_entry_style_id
              render_number(para, bib, style)
              para << reference_text(bib)
            end
          end
        end

        class TermSectionRenderer
          include Base
          def render(node)
            Array(node.term).each do |term|
              render_term(term)
            end
          end
          def render_term(term)
            preferred = term.preferred
            text = preferred ? Array(preferred.text).join : ""
            doc << build_paragraph(text, style: term_style_id)
          end
          def term_style_id = resolver.lookup(:terms) || "af"
        end

        class DefinitionsRenderer
          include Base
          def render(node)
            title = build_paragraph("定義", style: heading_style_id(1))
            doc << title
          end
          def heading_style_id(level) = resolver.lookup("heading#{level}".to_sym) || "afffff4"
        end

        class CommentaryRenderer
          include Base
          def render(node)
            title = build_paragraph("解説", style: heading_style_id(1))
            doc << title
          end
          def heading_style_id(level) = resolver.lookup("heading#{level}".to_sym) || "afffff4"
        end

        class IndexRenderer
          include Base
          def render(node)
            title = build_paragraph("索引", style: heading_style_id(1))
            doc << title
          end
          def heading_style_id(level) = resolver.lookup("heading#{level}".to_sym) || "afffff4"
        end

        class AmendRenderer
          include Base
          def render(node)
            doc << build_paragraph("[amend]", style: "af")
          end
        end
      end
    end
  end
end
