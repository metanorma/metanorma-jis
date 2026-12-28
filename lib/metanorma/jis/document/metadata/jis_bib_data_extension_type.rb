# frozen_string_literal: true

module Metanorma
  module Jis::Document
    module Metadata
      # ISO bibdata ext plus the JDT2026 editorial metadata of JIS.
      class JisBibDataExtensionType < Metanorma::IsoDocument::Metadata::IsoBibDataExtensionType
        attribute :revision_type, :string
        attribute :legal_route, :string
        attribute :based_on_association_standard,
                  JisBasedOnAssociationStandard
        attribute :proposer, :string, collection: true
        attribute :tr_ts_type, :string
        attribute :competent_minister, :string, collection: true
        attribute :drafter, JisDrafter, collection: true
        attribute :patent, JisPatent, collection: true
        attribute :parts, JisParts

        xml do
          ordered
          map_element "revision-type", to: :revision_type
          map_element "legal-route", to: :legal_route
          map_element "based-on-association-standard",
                      to: :based_on_association_standard
          map_element "proposer", to: :proposer
          map_element "tr-ts-type", to: :tr_ts_type
          map_element "competent-minister", to: :competent_minister
          map_element "drafter", to: :drafter
          map_element "patent", to: :patent
          map_element "parts", to: :parts
        end
      end
    end
  end
end
