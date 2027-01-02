# frozen_string_literal: true

module Metanorma
  module Jis
    module Docx
      module Renderers
        # Class-keyed dispatch from model class to renderer class.
        # Mirrors metanorma-iso's Renderers::Registry.
        #
        # Uses class-name strings (lazy resolution) so the table can
        # reference classes that may not all be loaded at table
        # definition time. Adding a new block type = adding one entry
        # to the table. OCP: no edit to render() dispatch logic.
        class Registry
          BLOCK_RENDERERS = {
            "Metanorma::Document::Components::Paragraphs::ParagraphBlock" => :ParagraphRenderer,
            "Metanorma::Document::Components::Tables::TableBlock" => :TableRenderer,
            "Metanorma::Document::Components::Lists::OrderedList" => :OrderedListRenderer,
            "Metanorma::Document::Components::Lists::UnorderedList" => :UnorderedListRenderer,
            "Metanorma::Document::Components::Lists::DefinitionList" => :DefinitionListRenderer,
            "Metanorma::Document::Components::Blocks::NoteBlock" => :NoteRenderer,
            "Metanorma::Jis::Docx::Model::Preface::Note" => :NoteRenderer,
            "Metanorma::Document::Components::AncillaryBlocks::ExampleBlock" => :ExampleRenderer,
            "Metanorma::Document::Components::MultiParagraph::AdmonitionBlock" => :AdmonitionRenderer,
            "Metanorma::Document::Components::MultiParagraph::QuoteBlock" => :QuoteRenderer,
            "Metanorma::Document::Components::AncillaryBlocks::FigureBlock" => :FigureRenderer,
            "Metanorma::Document::Components::AncillaryBlocks::FormulaBlock" => :FormulaRenderer,
            "Metanorma::Document::Components::AncillaryBlocks::SourcecodeBlock" => :SourcecodeRenderer,
          }.freeze

          ReferencesSection =
            Metanorma::Standoc::Document::Sections::StandardReferencesSection

          SECTION_RENDERERS = {
            IsoDocument::Sections::IsoTermsSection.name => :ClauseRenderer,
            IsoDocument::Terms::IsoTerm.name => :TermRenderer,
            "Metanorma::Jis::Docx::Model::Sections::JisSections" => :SectionsRenderer,
            "Metanorma::Jis::Docx::Model::Sections::JisCommentarySection" => :CommentaryRenderer,
            "Metanorma::Jis::Docx::Model::Sections::JisIndexSection" => :IndexRenderer,
            "Metanorma::Document::Components::Sections::ReferencesSection" => :ReferencesRenderer,
            ReferencesSection.name => :ReferencesRenderer,
            Model::Sections::JisReferencesSection.name => :ReferencesRenderer,
          }.freeze

          # IsoDocument can be an alias for Iso::Document. Use the same
          # canonical class name that the parsed node reports.
          CLAUSE_RENDERERS = {
            IsoDocument::Sections::IsoClauseSection.name => :ClauseRenderer,
            "Metanorma::Jis::Docx::Model::Sections::JisClauseSection" => :ClauseRenderer,
            IsoDocument::Sections::IsoAnnexSection.name => :AnnexRenderer,
            "Metanorma::Jis::Docx::Model::Sections::JisAnnexSection" => :AnnexRenderer,
          }.freeze

          SPECIAL_RENDERERS = {
            "Metanorma::Document::Components::EmptyElements::PageBreakElement" => :PageBreakRenderer,
            "Metanorma::Document::Components::EmptyElements::HorizontalRuleElement" => :HorizontalRuleRenderer,
          }.freeze

          attr_reader :section_manager, :language, :allocator, :inline_renderer

          def initialize(doc:, resolver:, language: "ja", footnotes: nil,
                         section_manager: SectionManager.new(doc))
            @doc = doc
            @resolver = resolver
            @allocator = doc.allocator
            @inline_renderer = InlineRenderer.new(resolver,
                                                  footnotes: footnotes)
            @language = language
            @section_manager = section_manager
            @instances = {}
          end

          def render(node, **)
            renderer_symbol = lookup(node)
            return nil unless renderer_symbol

            @instances[renderer_symbol] ||= build_renderer(renderer_symbol)
            @instances[renderer_symbol].render(node, **)
          end

          private

          def lookup(node)
            if node.is_a?(Model::Sections::JisAnnexSection) && node.commentary
              return :CommentaryRenderer
            end

            class_name = node.class.name
            BLOCK_RENDERERS[class_name] ||
              SECTION_RENDERERS[class_name] ||
              CLAUSE_RENDERERS[class_name] ||
              SPECIAL_RENDERERS[class_name]
          end

          def build_renderer(renderer_symbol)
            klass = Renderers.const_get(renderer_symbol)
            klass.new(doc: @doc, resolver: @resolver, registry: self)
          end
        end
      end
    end
  end
end
