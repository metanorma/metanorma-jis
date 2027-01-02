# frozen_string_literal: true

require "lutaml/model"

module Metanorma
  module Jis
    module Docx
      module Model
        # Cover metadata from presentation XML bibdata.
        class Cover < Lutaml::Model::Serializable
          class Title < Metanorma::Document::Components::Inline::TitleWithAnnotationElement
            attribute :language, :string
            attribute :type, :string

            xml do
              element "title"
              namespace Namespace
              mixed_content
              map_attribute "language", to: :language
              map_attribute "type", to: :type
            end

            def self.for_language(titles, language)
              localized = Array(titles).select { |t| t.language == language }
              by_type = localized.group_by(&:type)
              candidates = by_type.values_at("main", nil, "title-main")
              candidates.compact.first&.first
            end
          end

          # Presentation XML adds localized labels alongside metadata codes.
          class CodeEntry < Lutaml::Model::Serializable
            attribute :language, :string
            attribute :value, :string

            def self.code(entries)
              entry = entries.find { |e| e.language.to_s.empty? }
              (entry || entries.first)&.value
            end
          end

          class DoctypeEntry < CodeEntry
            xml do
              element "doctype"
              namespace Namespace
              map_attribute "language", to: :language
              map_content to: :value
            end
          end

          class EditionEntry < CodeEntry
            xml do
              element "edition"
              namespace Namespace
              map_attribute "language", to: :language
              map_content to: :value
            end
          end

          class StageEntry < CodeEntry
            xml do
              element "stage"
              namespace Namespace
              map_attribute "language", to: :language
              map_content to: :value
            end
          end

          class Status < Lutaml::Model::Serializable
            attribute :stages, StageEntry, collection: true

            xml do
              element "status"
              namespace Namespace
              map_element "stage", to: :stages
            end
          end

          class Copyright < Lutaml::Model::Serializable
            attribute :from, :string

            xml do
              element "copyright"
              namespace Namespace
              map_element "from", to: :from
            end
          end

          class ProjectNumber < Lutaml::Model::Serializable
            attribute :amendment, :string
            attribute :corrigendum, :string

            def amendment_number
              corrigendum || amendment
            end

            xml do
              element "project-number"
              namespace Namespace
              map_attribute "amendment", to: :amendment
              map_attribute "corrigendum", to: :corrigendum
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

            def self.preferred(entries)
              ids = Array(entries)
              entry = ids.find { |id| id.type == "JIS" } ||
                ids.find(&:primary) || ids.first
              entry&.value
            end
          end

          class Bibitem < Lutaml::Model::Serializable
            attribute :docidentifier_entries, DocidentifierEntry,
                      collection: true
            attribute :titles, Title, collection: true

            def docidentifier
              DocidentifierEntry.preferred(docidentifier_entries)
            end

            xml do
              element "bibitem"
              namespace Namespace
              map_element "docidentifier", to: :docidentifier_entries
              map_element "title", to: :titles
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
              when /\A(identical|IDT)\b/i then :idt
              when /\A(modified|MOD)\b/i then :mod
              when /\A(non-equivalent|not equivalent|NEQ)\b/i then :neq
              end
            end
          end

          # `<bibdata>/<ext>`: doctype and structured identifier metadata.
          class Ext < Lutaml::Model::Serializable
            attribute :doctype_entries, DoctypeEntry, collection: true
            attribute :subdoctype, :string
            attribute :drafter, :string
            attribute :proposer, :string
            attribute :structuredidentifier, StructuredIdentifier

            # The unlocalized entry is the doctype code; fall back to the
            # first entry when every one carries a language.
            def doctype
              DoctypeEntry.code(doctype_entries)
            end

            xml do
              element "ext"
              namespace Namespace
              map_element "doctype", to: :doctype_entries
              map_element "subdoctype", to: :subdoctype
              map_element "drafter", to: :drafter
              map_element "proposer", to: :proposer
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
          attribute :language, :string
          attribute :year, :string
          attribute :copyright, Copyright
          attribute :edition, :string
          attribute :editions, EditionEntry, collection: true
          attribute :status, Status
          attribute :stage, :string
          attribute :committee, :string
          attribute :titles, Title, collection: true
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

          def docidentifier
            @docidentifier ||
              DocidentifierEntry.preferred(docidentifier_entries)
          end

          def year
            @year || copyright&.from
          end

          def edition
            @edition || EditionEntry.code(editions)
          end

          def stage
            @stage || StageEntry.code(Array(status&.stages))
          end

          def title_ja(formatted: false)
            @title_ja || title_for("ja", formatted)
          end

          def title_en(formatted: false)
            @title_en || title_for("en", formatted)
          end

          # An explicit `intl_alignment:` wins; otherwise it is read from the
          # `adoptedFrom` relations: `:none` without any, nil if unrecognized.
          def intl_alignment
            return @intl_alignment unless @intl_alignment.nil?
            return :none if adoption_relations.empty?

            adoption_relations.filter_map(&:adoption_degree).first
          end

          def identical_standard_identifier
            relation = adoption_relations.find do |rel|
              rel.adoption_degree == :idt
            end
            relation&.bibitem&.docidentifier
          end

          def parent_docidentifier
            return @parent_docidentifier if @parent_docidentifier

            parent = updated_standard&.docidentifier
            dated_parent(parent&.sub(/\AJIS\s+/, ""))
          end

          def amendment_number
            project = ext&.structuredidentifier&.project_number
            @amendment_number || project&.amendment_number ||
              amendment_part(:number)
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
            ["amendment", "technical-corrigendum"].include?(routing_doctype)
          end

          def routing_doctype
            return ext.subdoctype if JIS_DOCTYPES.include?(ext&.subdoctype)

            doctype || "japanese-industrial-standard"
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
            map_element "title", to: :titles
            map_element "relation", to: :relations
            map_element "docidentifier", to: :docidentifier_entries
            map_element "docnumber", to: :docnumber
            map_element "copyright", to: :copyright
            map_element "edition", to: :editions
            map_element "status", to: :status
            map_element "language", to: :language
          end

          private

          def title_for(language, formatted)
            title = Title.for_language(titles, language)
            if !title && amendment?
              title = Title.for_language(updated_standard&.titles, language)
            end
            return title if formatted || !title

            Metanorma::Document::PlainText.call(title)
          end

          def updated_standard
            relations.find { |relation| relation.type == "updates" }&.bibitem
          end

          # An undated updates relation can omit the base standard's year.
          def dated_parent(parent)
            base = amendment_part(:base)&.sub(/\AJIS\s+/, "")
            return base unless parent

            base&.start_with?("#{parent}:", "#{parent}：") ? base : parent
          end

          # AsciiDoc :updates: can supply the base only in the amendment ID.
          def amendment_part(key)
            pattern = %r{\A(?<base>.+)/(?:AMD|COR)\s+(?<number>\d+)}i
            docidentifier&.slice(pattern, key)
          end

          def adoption_relations
            Array(relations).select { |rel| rel.type == "adoptedFrom" }
          end
        end
      end
    end
  end
end
