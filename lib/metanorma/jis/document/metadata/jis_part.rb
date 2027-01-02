# frozen_string_literal: true

module Metanorma
  module Jis::Document
    module Metadata
      # An entry of the part list (部編成) of a multi-part JIS.
      class JisPart < Lutaml::Model::Serializable
        attribute :number, :string
        attribute :title_ja, :string
        attribute :title_en, :string

        xml do
          element "part"
          map_attribute "number", to: :number
          map_element "title-ja", to: :title_ja
          map_element "title-en", to: :title_en
        end
      end
    end
  end
end
