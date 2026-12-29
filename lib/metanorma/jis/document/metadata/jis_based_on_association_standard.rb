# frozen_string_literal: true

module Metanorma
  module Jis::Document
    module Metadata
      # The association standard (団体規格) a JIS is based on.
      class JisBasedOnAssociationStandard < Lutaml::Model::Serializable
        attribute :docidentifier,
                  Metanorma::IsoDocument::Metadata::DocIdentifier
        attribute :name, :string

        xml do
          element "based-on-association-standard"
          map_element "docidentifier", to: :docidentifier
          map_element "name", to: :name
        end
      end
    end
  end
end
