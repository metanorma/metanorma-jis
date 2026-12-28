# frozen_string_literal: true

module Metanorma
  module Jis::Document
    module Metadata
      # A patent notice of a JIS: whether the patent is confirmed, and
      # who holds it.
      class JisPatent < Lutaml::Model::Serializable
        attribute :state, :string
        attribute :holder_name, :string
        attribute :holder_address, :string

        xml do
          element "patent"
          map_attribute "state", to: :state
          map_element "holder-name", to: :holder_name
          map_element "holder-address", to: :holder_address
        end
      end
    end
  end
end
