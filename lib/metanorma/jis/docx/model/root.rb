# frozen_string_literal: true

require "lutaml/model"

module Metanorma
  module Jis
    module Docx
      module Model
        class Preface < Lutaml::Model::Serializable
          attribute :abstract, Sections::JisClauseSection
          attribute :foreword, Sections::JisClauseSection
          attribute :clause, Sections::JisClauseSection, collection: true
          attribute :introduction, Sections::JisClauseSection
          attribute :acknowledgements, Sections::JisClauseSection

          xml do
            element "preface"
            ordered

            map_element "abstract", to: :abstract
            map_element "foreword", to: :foreword
            map_element "clause", to: :clause
            map_element "introduction", to: :introduction
            map_element "acknowledgements", to: :acknowledgements
          end
        end

        class Boilerplate < Lutaml::Model::Serializable
          attribute :paragraphs, Metanorma::Document::Components::Paragraphs::ParagraphBlock,
                    collection: true
          attribute :clause, Sections::JisClauseSection, collection: true
          attribute :copyright, Sections::JisClauseSection, collection: true
          attribute :license, Sections::JisClauseSection, collection: true
          attribute :legal, Sections::JisClauseSection, collection: true
          attribute :feedback, Sections::JisClauseSection, collection: true

          def cover_statements
            Array(copyright) + Array(feedback)
          end

          xml do
            element "boilerplate"
            ordered

            map_element "p", to: :paragraphs
            map_element "clause", to: :clause
            map_element "copyright-statement", to: :copyright
            map_element "license-statement", to: :license
            map_element "legal-statement", to: :legal
            map_element "feedback-statement", to: :feedback
          end
        end

        class Root < Lutaml::Model::Serializable
          attribute :cover, Cover
          attribute :boilerplate, Boilerplate
          attribute :preface, Preface
          attribute :foreword, Metanorma::Jis::Docx::Model::Sections::JisClauseSection
          attribute :introduction, Metanorma::Jis::Docx::Model::Sections::JisClauseSection
          attribute :sections, Metanorma::Jis::Docx::Model::Sections::JisSections
          attribute :annex, Metanorma::Jis::Docx::Model::Sections::JisAnnexSection,
                    collection: true
          attribute :commentary, Metanorma::Jis::Docx::Model::Sections::JisCommentarySection,
                    collection: true
          attribute :index, Metanorma::Jis::Docx::Model::Sections::JisIndexSection

          xml do
            element "jis-standard"
            namespace Namespace

            map_element "bibdata", to: :cover
            map_element "boilerplate", to: :boilerplate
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
