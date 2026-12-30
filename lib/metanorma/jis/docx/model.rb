# frozen_string_literal: true

# JIS presentation-XML document model — `Metanorma::Jis::Docx::Model`.
#
# This is the typed interface between presentation XML (<jis-standard>)
# and the DOCX Adapter: XML is parsed once into a typed model that serves
# many renderers.
#
# Architecture (mirrors `Metanorma::IsoDocument`):
#   lib/metanorma/jis/docx/model.rb        <- this file (autoloads)
#   lib/metanorma/jis/docx/model/root.rb   <- Metanorma::Jis::Docx::Model::Root
#   lib/metanorma/jis/docx/model/cover.rb  <- typed cover metadata
#   lib/metanorma/jis/docx/model/sections/*.rb
#   lib/metanorma/jis/docx/model/terms/*.rb
#
# Serialization is exclusively via lutaml-model — no hand-rolled to_h / from_h.
# Section-type dispatch drives the Adapter's Renderers::Registry (OCP):
# each new section type = one model class + one renderer class + one
# registration line in the registry.
#
# Distinct from Metanorma::Jis::Document (the semantic <metanorma> model
# registered in the :jis_document lutaml register): this model parses the
# isodoc presentation XML that the DOCX Adapter consumes.

require "metanorma/document"

module Metanorma
  module Jis
    module Docx
      module Model
        autoload :Root, "#{__dir__}/model/root"
        autoload :Cover, "#{__dir__}/model/cover"
        autoload :Namespace, "#{__dir__}/model/namespace"
        autoload :Sections, "#{__dir__}/model/sections"
        autoload :Terms, "#{__dir__}/model/terms"
      end
    end
  end
end
