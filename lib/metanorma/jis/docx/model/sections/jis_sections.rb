# frozen_string_literal: true

require "lutaml/model"

module Metanorma
  module Jis
    module Docx
      module Model
        module Sections
          # Container for the JIS <sections> element. Inherits clause, terms,
          # definitions, references, etc. from IsoSections, with JIS-typed
          # clauses so DOCX child mappings apply throughout the body.
          class JisSections < Metanorma::IsoDocument::Sections::IsoSections
            attribute :introduction, JisClauseSection
            attribute :clause, JisClauseSection, collection: true

            xml do
              element "sections"
              ordered
              map_element "introduction", to: :introduction
            end
          end
        end
      end
    end
  end
end
