# frozen_string_literal: true

module Metanorma
  module Jis::Document
    module Metadata
      class JisBibDataExtensionType < Metanorma::IsoDocument::Metadata::IsoBibDataExtensionType
        attribute :competent_minister, :string
        attribute :drafter, :string
        attribute :proposer, :string
        attribute :classification, :string
        attribute :investigative_organization_chair, :string
        attribute :investigative_committee_chair, :string
        attribute :same_year_revision, :boolean

        xml do
          element "ext"
          map_element "competent-minister", to: :competent_minister
          map_element "drafter", to: :drafter
          map_element "proposer", to: :proposer
          map_element "classification", to: :classification
          map_element "investigative-organization-chair",
                      to: :investigative_organization_chair
          map_element "investigative-committee-chair",
                      to: :investigative_committee_chair
          map_element "same-year-revision", to: :same_year_revision
        end
      end
    end
  end
end
