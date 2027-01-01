# frozen_string_literal: true

require "isodoc"
require "metanorma-iso"
require "uniword"

module Metanorma
  module Jis
    module Docx
      autoload :Model, "metanorma/jis/docx/model"
      autoload :Adapter, "metanorma/jis/docx/adapter"
      autoload :BodyVariant, "metanorma/jis/docx/body_variant"
      autoload :StyleMapping, "metanorma/jis/docx/style_mapping"
      autoload :TemplateRouter, "isodoc/jis/docx/template_router"
      autoload :StyleResolver, "metanorma/jis/docx/style_resolver"
      autoload :CoverRenderer, "metanorma/jis/docx/cover_renderer"
      autoload :BodyRenderer, "metanorma/jis/docx/body_renderer"
      autoload :InlineRenderer, "metanorma/jis/docx/inline_renderer"
      autoload :SectionParts, "metanorma/jis/docx/section_parts"
      autoload :SectionManager, "metanorma/jis/docx/section_manager"
      autoload :Walker, "metanorma/jis/docx/walker"
      autoload :Renderers, "metanorma/jis/docx/renderers"
      autoload :Errors, "metanorma/jis/docx/errors"
    end
  end
end
