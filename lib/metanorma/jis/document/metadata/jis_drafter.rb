# frozen_string_literal: true

module Metanorma
  module Jis::Document
    module Metadata
      # The drafter (原案作成者) of a JIS.
      class JisDrafter < Lutaml::Model::Serializable
        attribute :text, :string
        attribute :name, :string
        attribute :address, :string
        attribute :phone, :string

        def self.cast(value)
          value.is_a?(String) ? new(text: value) : super
        end

        def value
          text || self
        end

        def text
          @text unless name || address || phone
        end

        xml do
          element "drafter"
          map_content to: :text
          map_element "name", to: :name
          map_element "address", to: :address
          map_element "phone", to: :phone
        end
      end
    end
  end
end
