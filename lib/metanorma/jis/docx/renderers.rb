# frozen_string_literal: true

module Metanorma
  module Jis
    module Docx
      module Renderers
        autoload :Base, "metanorma/jis/docx/renderers/base"
        autoload :AmendmentOpeningRenderer,
                 "metanorma/jis/docx/renderers/amendment_opening"
        autoload :Registry, "metanorma/jis/docx/renderers/registry"
        autoload :CoverNoticesRenderer,
                 "metanorma/jis/docx/renderers/cover_notices"
        autoload :ParagraphRenderer, "metanorma/jis/docx/renderers/paragraph"
        autoload :PrefaceRenderer, "metanorma/jis/docx/renderers/preface"
        autoload :ClauseRenderer, "metanorma/jis/docx/renderers/clause"
        autoload :AnnexRenderer, "metanorma/jis/docx/renderers/clause"
        autoload :OrderedListRenderer, "metanorma/jis/docx/renderers/order"
        autoload :UnorderedListRenderer, "metanorma/jis/docx/renderers/order"
        autoload :TableRenderer, "metanorma/jis/docx/renderers/table"
        autoload :AdmonitionRenderer, "metanorma/jis/docx/renderers/blocks"
        autoload :DefinitionListRenderer, "metanorma/jis/docx/renderers/blocks"
        autoload :ExampleRenderer, "metanorma/jis/docx/renderers/blocks"
        autoload :FigureRenderer, "metanorma/jis/docx/renderers/blocks"
        autoload :FormulaRenderer, "metanorma/jis/docx/renderers/blocks"
        autoload :HorizontalRuleRenderer, "metanorma/jis/docx/renderers/blocks"
        autoload :NoteRenderer, "metanorma/jis/docx/renderers/blocks"
        autoload :PageBreakRenderer, "metanorma/jis/docx/renderers/blocks"
        autoload :QuoteRenderer, "metanorma/jis/docx/renderers/blocks"
        autoload :SourcecodeRenderer, "metanorma/jis/docx/renderers/blocks"
        autoload :AmendRenderer, "metanorma/jis/docx/renderers/sections"
        autoload :CommentaryRenderer, "metanorma/jis/docx/renderers/commentary"
        autoload :DefinitionsRenderer, "metanorma/jis/docx/renderers/sections"
        autoload :IndexRenderer, "metanorma/jis/docx/renderers/sections"
        autoload :ReferencesRenderer, "metanorma/jis/docx/renderers/sections"
        autoload :SectionsContainerRenderer,
                 "metanorma/jis/docx/renderers/sections"
        autoload :SectionsRenderer, "metanorma/jis/docx/renderers/sections"
        autoload :TermSectionRenderer, "metanorma/jis/docx/renderers/sections"
      end
    end
  end
end
