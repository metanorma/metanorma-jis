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
            # Index xrefs carry a range endpoint that ordinary xrefs omit.
            class PageReference < Metanorma::Document::Components::Inline::XrefElement
              attribute :to, :string

              xml do
                element "xref"
                map_attribute "to", to: :to
              end
            end

            class IndexList < Metanorma::Document::Components::Lists::UnorderedList
              class Item < Metanorma::Document::Components::Lists::ListItem
                attribute :xref, PageReference, collection: true
                attribute :unordered_lists, IndexList, collection: true

                xml do
                  element "li"
                  mixed_content
                  map_element "xref", to: :xref
                end

                def page_targets
                  return xref.map { |ref| [ref.target, ref.to] } if xref.any?

                  semx.flat_map(&:fmt_xref).map { |ref| [ref.target] }
                end
              end

              attribute :listitem, Item, collection: true

              xml do
                element "ul"
                ordered
              end
            end

            attribute :unordered_lists, IndexList, collection: true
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
