# frozen_string_literal: true

require "lutaml/model"

module Metanorma
  module Jis
    module Docx
      module Model
        class Preface < Lutaml::Model::Serializable
          attribute :foreword, Sections::JisClauseSection
          attribute :introduction, Sections::JisClauseSection
          attribute :clause, Sections::JisClauseSection, collection: true

          xml do
            element "preface"
            namespace Namespace
            map_element "foreword", to: :foreword
            map_element "introduction", to: :introduction
            map_element "clause", to: :clause
          end
        end

        class Root < Lutaml::Model::Serializable
          attribute :cover, Cover
          attribute :preface, Preface
          attribute :foreword, Metanorma::Jis::Docx::Model::Sections::JisClauseSection
          attribute :introduction, Metanorma::Jis::Docx::Model::Sections::JisClauseSection
          attribute :sections, Metanorma::Jis::Docx::Model::Sections::JisSections
          attribute :annex, Metanorma::Jis::Docx::Model::Sections::JisAnnexSection,
                    collection: true
          attribute :commentary, Metanorma::Jis::Docx::Model::Sections::JisCommentarySection,
                    collection: true
          attribute :index, Metanorma::Jis::Docx::Model::Sections::JisIndexSection

          def body_annexes
            Array(annex).reject(&:commentary)
          end

          def commentary_sections
            Array(commentary) + Array(annex).select(&:commentary)
          end

          xml do
            element "jis-standard"
            namespace Namespace

            map_element "bibdata", to: :cover
            map_element "preface", to: :preface
            map_element "foreword", to: :foreword
            map_element "introduction", to: :introduction
            map_element "sections", to: :sections
            map_element "annex", to: :annex
            map_element "commentary", to: :commentary
            map_element "index", to: :index
          end
        end
      end
    end
  end
end
