# frozen_string_literal: true

require "lutaml/model"

module IsoDoc
  module Jis
    module Docx
      module Model
        # Cover metadata for JIS documents. Single class with doctype-driven
        # field presence — behavior is identical, only data varies. The cover
        # layout is selected by `doctype` in the Adapter's CoverRenderer.
        #
        # Fields are populated from `<bibdata>` in the presentation XML. The
        # Liquid templates in lib/metanorma/jis/boilerplate/ consume these
        # fields when rendering the cover page.
        class Cover < Lutaml::Model::Serializable
          # `<doctype>` entry inside `<bibdata>/<ext>`. The presentation step
          # adds a localized label (`language="ja"`) next to the doctype code.
          class DoctypeEntry < Lutaml::Model::Serializable
            attribute :language, :string
            attribute :value, :string

            xml do
              element "doctype"
              namespace Namespace
              map_attribute "language", to: :language
              map_content to: :value
            end
          end

          # `<bibdata>/<ext>`: only the doctype entries are read.
          class Ext < Lutaml::Model::Serializable
            attribute :doctype_entries, DoctypeEntry, collection: true

            # The unlocalized entry is the doctype code; fall back to the
            # first entry when every one carries a language.
            def doctype
              entry = doctype_entries.find { |e| e.language.to_s.empty? } ||
                doctype_entries.first
              entry&.value
            end

            xml do
              element "ext"
              namespace Namespace
              map_element "doctype", to: :doctype_entries
            end
          end

          JIS_DOCTYPES = %w[
            japanese-industrial-standard
            technical-report
            technical-specification
            amendment
            technical-corrigendum
          ].freeze

          INTERNATIONAL_ALIGNMENT = %i[idt mod neq none].freeze

          class Ext < Lutaml::Model::Serializable
            attribute :document_type, :string

            xml do
              element "ext"
              map_element "doctype", to: :document_type
            end
          end

          class Relation < Lutaml::Model::Serializable
            class Bibitem < Lutaml::Model::Serializable
              attribute :docidentifier, :string

              xml do
                element "bibitem"
                map_element "docidentifier", to: :docidentifier
              end
            end

            attribute :type, :string
            attribute :description, :string
            attribute :bibitem, Bibitem

            xml do
              element "relation"
              map_attribute "type", to: :type
              map_element "description", to: :description
              map_element "bibitem", to: :bibitem
            end

            def adoption_degree
              case description
              when /\Aidentical/ then :idt
              when /\Amodified/ then :mod
              end
            end
          end

          attribute :doctype, :string
          attribute :ext, Ext
          attribute :docidentifier, :string
          attribute :docidentifier_undated, :string
          attribute :docnumber, :string
          attribute :year, :string
          attribute :committee, :string
          attribute :title_ja, :string
          attribute :title_en, :string
          attribute :intl_alignment, :symbol
          attribute :parent_docidentifier, :string
          attribute :ext, Ext
          attribute :relations, Relation, collection: true

          def doctype
            @doctype || ext&.document_type
          end

          def intl_alignment
            return @intl_alignment unless @intl_alignment.nil?

            adoptions = adoption_relations
            return :none if adoptions.empty?

            adoptions.each do |relation|
              degree = relation.adoption_degree
              return degree if degree
            end
            nil
          end

          # An explicit `doctype:` wins; otherwise it is read from `<ext>`.
          def doctype
            super || ext&.doctype
          end

          def valid_doctype?
            JIS_DOCTYPES.include?(doctype)
          end

          def valid_alignment?
            INTERNATIONAL_ALIGNMENT.include?(intl_alignment)
          end

          def dual_language?
            !title_ja.to_s.empty? && !title_en.to_s.empty?
          end

          def amendment?
            ["amendment", "technical-corrigendum"].include?(doctype)
          end

          def modified_adoption?
            intl_alignment == :mod
          end

          def international_direction?
            !adoption_relations.empty?
          end

          xml do
            element "bibdata"
            map_element "ext", to: :ext
            map_element "docidentifier", to: :docidentifier
            map_element "docnumber", to: :docnumber
            map_element "ext", to: :ext
            map_element "relation", to: :relations
          end

          private

          def adoption_relations
            Array(relations).select { |relation| relation.type == "adoptedFrom" }
          end
        end
      end
    end
  end
end
