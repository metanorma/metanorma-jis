# frozen_string_literal: true

require "lutaml/model"

module Metanorma
  module Jis
    module Docx
      module Model
        module Sections
          # Presentation indexsect carries a clause's title and list blocks.
          # The older index form supplies pre-grouped terms instead.
          class JisIndexSection < JisClauseSection
            attribute :kana_index, :string, collection: true
            attribute :latin_index, :string, collection: true

            xml do
              element "index"
              ordered

              map_element "kana-index", to: :kana_index
              map_element "latin-index", to: :latin_index
            end
          end
        end
      end
    end
  end
end
