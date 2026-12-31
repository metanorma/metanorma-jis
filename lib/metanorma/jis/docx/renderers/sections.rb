# frozen_string_literal: true

module Metanorma
  module Jis
    module Docx
      module Renderers
        # Section renderers. Each handles one section model type and
        # dispatches its child blocks through the document's registry.

        class SectionsContainerRenderer
          include Base

          def render(node)
            registry.render(node.introduction) if node.introduction
            Array(node.clause).each { |clause| registry.render(clause) }
          end
        end

        # Alias for SectionsContainer (some metanorma-document versions
        # name it differently).
        SectionsRenderer = SectionsContainerRenderer

        class ReferencesRenderer
          include Base

          def render(node)
            title = build_paragraph("引用規格", style: bibliography_style_id)
            doc << title
            Array(node.bibitem).each do |bib|
              doc << build_paragraph(bib_text(bib),
                                     style: biblio_entry_style_id)
            end
          end

          def bibliography_style_id = resolver.lookup(:bibliography) || "aff1"
          def biblio_entry_style_id = resolver.lookup(:biblio_entry) || "af"

          def bib_text(bib)
            id = Array(bib.docidentifier).join
            title = Array(bib.title).join
            "#{id}　#{title}".strip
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

          def render(_node)
            title = build_paragraph("定義", style: heading_style_id(1))
            doc << title
          end

          def heading_style_id(level)
            resolver.lookup(:"heading#{level}") || "afffff4"
          end
        end

        class CommentaryRenderer < ClauseRenderer
          def render_title(node, level)
            return super if node.fmt_title || node.title

            doc << paragraph("解説", heading_style(level))
          end
        end

        class IndexRenderer
          include Base

          def render(node)
            title = resolver.paragraph_style(:heading1)
            doc << build_paragraph("索引", style: title)
            style = resolver.paragraph_style(:body_text)
            entries(node).each do |text|
              doc << build_paragraph(text, style: style)
            end
          end

          def entries(node) = Array(node.kana_index) + Array(node.latin_index)
        end

        class AmendRenderer
          include Base

          def render(_node)
            doc << build_paragraph("[amend]", style: "af")
          end
        end
      end
    end
  end
end
