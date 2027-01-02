# frozen_string_literal: true

module Metanorma
  module Jis::Document
    module Metadata
      # The part list (部編成) of a multi-part JIS.
      class JisParts < Lutaml::Model::Serializable
        attribute :part, JisPart, collection: true

        xml do
          element "parts"
          map_element "part", to: :part
        end
      end
    end
  end
end
