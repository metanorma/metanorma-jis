# frozen_string_literal: true

module Metanorma
  module Jis
    module Docx
      module Renderers
        # Section renderers. Each handles one section model type and
        # dispatches its child blocks through the document's registry.

        class SectionsContainerRenderer < ClauseRenderer
          def render(node)
            child_blocks(node).each do |section|
              case section
              when IsoDocument::Sections::IsoClauseSection,
                   IsoDocument::Sections::IsoTermsSection
                registry.render(section)
              end
            end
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

        class TermRenderer
          include Base

          # The presentation copies carry the index bookmarks. The source
          # designations and definitions contain only their original IDs.
          def render(term)
            render_heading(term)
            render_definition(term.fmt_definition)
            term.term.each { |child| render(child) }
          end

          private

          def render_heading(term)
            doc << paragraph(term.fmt_name, :term_num) if term.fmt_name
            term.fmt_preferred.each { |name| doc << paragraph(name, :terms) }
          end

          def render_definition(definition)
            return unless definition

            paragraphs = definition.p + definition.semx.flat_map(&:p)
            paragraphs.each { |p| doc << paragraph(p, :term_definition) }
          end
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
