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
        # Name, address and phone, or the plain text of the :drafter:
        # document attribute.
        attribute :drafter, [JisDrafter, :string], collection: true
        # Nested XML serialization skips union collections. Map both
        # forms through a single element type and keep the public values.
        attribute :drafter_elements, JisDrafter, collection: true,
                                                 initialize_empty: false
        attribute :patent, JisPatent, collection: true
        attribute :parts, JisParts
        attribute :classification, :string
        attribute :investigative_organization_chair, :string
        attribute :investigative_committee_chair, :string
        attribute :same_year_revision, :boolean

        key_value do
          JisBibDataExtensionType.attributes.each_key do |field|
            map field.to_s, to: field unless field == :drafter_elements
          end
        end

        xml do
          element "ext"
          ordered
          map_element "revision-type", to: :revision_type
          map_element "legal-route", to: :legal_route
          map_element "based-on-association-standard",
                      to: :based_on_association_standard
          map_element "proposer", to: :proposer
          map_element "tr-ts-type", to: :tr_ts_type
          map_element "competent-minister", to: :competent_minister
          map_element "drafter", to: :drafter_elements
          map_element "patent", to: :patent
          map_element "parts", to: :parts
          map_element "classification", to: :classification
          map_element "investigative-organization-chair",
                      to: :investigative_organization_chair
          map_element "investigative-committee-chair",
                      to: :investigative_committee_chair
          map_element "same-year-revision", to: :same_year_revision
        end

        # These elements can repeat. A single plain-text value reads as a
        # string, anything else as a list.
        def proposer
          text_or_list(@proposer)
        end

        def competent_minister
          text_or_list(@competent_minister)
        end

        def drafter
          text_or_list(@drafter)
        end

        def drafter_elements
          Array(drafter).map do |value|
            value.is_a?(String) ? JisDrafter.new(text: value) : value
          end
        end

        def drafter_elements=(values)
          return if values.nil?

          self.drafter = Array(values).map do |entry|
            entry.name || entry.address || entry.phone ? entry : entry.text
          end
        end

        private

        def text_or_list(values)
          return values unless values.is_a?(Array) && values.one?

          values.first.is_a?(String) ? values.first : values
        end
      end
    end
  end
end
