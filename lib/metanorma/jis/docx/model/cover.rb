# frozen_string_literal: true

require "lutaml/model"

module Metanorma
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

          class ProjectNumber < Lutaml::Model::Serializable
            attribute :amendment, :string

            xml do
              element "project-number"
              namespace Namespace
              map_attribute "amendment", to: :amendment
            end
          end

          class StructuredIdentifier < Lutaml::Model::Serializable
            attribute :project_number, ProjectNumber

            xml do
              element "structuredidentifier"
              namespace Namespace
              map_element "project-number", to: :project_number
            end
          end

          class DocidentifierEntry < Lutaml::Model::Serializable
            attribute :type, :string
            attribute :primary, :boolean
            attribute :value, :string

            xml do
              element "docidentifier"
              namespace Namespace
              map_attribute "type", to: :type
              map_attribute "primary", to: :primary
              map_content to: :value
            end
          end

          class Bibitem < Lutaml::Model::Serializable
            attribute :docidentifier_entries, DocidentifierEntry, collection: true

            def docidentifier
              entry = docidentifier_entries.find { |id| id.type == "JIS" } ||
                docidentifier_entries.first
              entry&.value
            end

            xml do
              element "bibitem"
              namespace Namespace
              map_element "docidentifier", to: :docidentifier_entries
            end
          end

          class Relation < Lutaml::Model::Serializable
            attribute :type, :string
            attribute :description, :string
            attribute :bibitem, Bibitem

            xml do
              element "relation"
              namespace Namespace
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

          # `<bibdata>/<ext>`: doctype and structured identifier metadata.
          class Ext < Lutaml::Model::Serializable
            attribute :doctype_entries, DoctypeEntry, collection: true
            attribute :structuredidentifier, StructuredIdentifier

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
              map_element "structuredidentifier", to: :structuredidentifier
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

          attribute :doctype, :string
          attribute :ext, Ext
          attribute :docidentifier, :string
          attribute :docidentifier_entries, DocidentifierEntry, collection: true
          attribute :docidentifier_undated, :string
          attribute :docnumber, :string
          attribute :year, :string
          attribute :committee, :string
          attribute :title_ja, :string
          attribute :title_en, :string
          attribute :intl_alignment, :symbol
          attribute :parent_docidentifier, :string
          attribute :amendment_number, :string
          attribute :relations, Relation, collection: true

          # An explicit `doctype:` wins; otherwise it is read from `<ext>`.
          def doctype
            super || ext&.doctype
          end

          # The cover and running heads share one standard number, even when
          # bibdata also carries publication identifiers such as an ISBN.
          def docidentifier
            @docidentifier || preferred_docidentifier&.value
          end

          # An explicit `intl_alignment:` wins; otherwise it is read from the
          # `adoptedFrom` relations: `:none` without any, nil if unrecognized.
          def intl_alignment
            return @intl_alignment unless @intl_alignment.nil?
            return :none if adoption_relations.empty?

            adoption_relations.filter_map(&:adoption_degree).first
          end

          def parent_docidentifier
            return @parent_docidentifier if @parent_docidentifier

            parent = updated_docidentifier || amendment_base_identifier
            parent&.sub(/\AJIS\s+/, "")
          end

          def amendment_number
            @amendment_number || ext&.structuredidentifier&.project_number&.amendment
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
            map_element "relation", to: :relations
            map_element "docidentifier", to: :docidentifier_entries
            map_element "docnumber", to: :docnumber
          end

          private

          def preferred_docidentifier
            entries = Array(docidentifier_entries)
            jis = entries.select { |id| id.type == "JIS" }
            candidates = jis.empty? ? entries : jis
            candidates.find(&:primary) || candidates.first
          end

          def updated_docidentifier
            update = relations.find { |relation| relation.type == "updates" }
            update&.bibitem&.docidentifier
          end

          # AsciiDoc :updates: can supply the base only in the amendment ID.
          def amendment_base_identifier
            docidentifier&.slice(%r{\A(.+)/AMD\s+}i, 1)
          end

          def adoption_relations
            Array(relations).select { |rel| rel.type == "adoptedFrom" }
          end
        end
      end
    end
  end
end
