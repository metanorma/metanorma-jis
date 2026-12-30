# frozen_string_literal: true

require "lutaml/model"

module Metanorma
  module Jis
    module Docx
      module Model
        module Sections
          # JIS clause — body section. Inherits all behavior from the shared
          # IsoClauseSection; JIS-specific numbering is produced by the
          # presentation XML (presentation_section.rb). Keeps recursive
          # clauses JIS-typed and carries page breaks for DOCX rendering.
          #
          # When the Adapter dispatches on class, it routes JisClauseSection
          # to Renderers::ClauseRenderer (or similar). Adding a new clause
          # variant = subclassing this + registering a renderer.
          class JisClauseSection < Metanorma::IsoDocument::Sections::IsoClauseSection
            attribute :clause, JisClauseSection, collection: true
            attribute :pagebreak,
                      Metanorma::Document::Components::EmptyElements::PageBreakElement,
                      collection: true

            xml do
              element "clause"
              ordered

              map_element "pagebreak", to: :pagebreak
            end
          end
        end
      end
    end
  end
end
