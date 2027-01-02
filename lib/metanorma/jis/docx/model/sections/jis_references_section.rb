# frozen_string_literal: true

module Metanorma
  module Jis
    module Docx
      module Model
        module Sections
          # Presentation identifiers can contain inline markup. The shared
          # string mapping retains only the text on either side of it.
          class JisReferencesSection < Metanorma::Standoc::Document::Sections::StandardReferencesSection
            class Identifier < Lutaml::Model::Serializable
              include Metanorma::Document::Components::Inline::Vocabulary

              attribute :type, :string
              attribute :scope, :string
              attribute :primary, :boolean

              xml do
                element "docidentifier"
                mixed_content
                map_attribute "type", to: :type
                map_attribute "scope", to: :scope
                map_attribute "primary", to: :primary
                map_content to: :text
                Metanorma::Document::Components::Inline::Vocabulary::VocabularyXmlMapping
                  .apply_inline_mappings(self)
              end

              def id = Metanorma::Document::PlainText.call(self)
            end

            class Bibitem < Metanorma::Document::Components::BibData::BibliographicItem
              attribute :docidentifier, Identifier, collection: true

              xml do
                element "bibitem"
              end
            end

            attribute :references, Bibitem, collection: true

            xml do
              element "references"
              ordered
            end
          end
        end
      end
    end
  end
end
