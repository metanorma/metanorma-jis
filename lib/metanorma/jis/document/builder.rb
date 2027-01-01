# frozen_string_literal: true

require "metanorma/iso/document/builder"

module Metanorma
  module Jis
    module Document
      # The JIS document builder: the ISO document vocabulary (the JIS
      # converter subclasses the ISO one) with the JIS-specific document
      # model choices on the metanorma model front end.
      class Builder < ::Metanorma::Iso::Document::Builder
        # The legacy JIS front end recognises section types from the
        # canonical English titles and the authored `[heading=...]`
        # declarations only; a Japanese title alone stays a plain clause
        # (JIS documents declare `[heading=terms and definitions]` where
        # the section is a terms clause). Restrict the title lookup to the
        # English label pack to keep that recognition.
        def title_clause_type(title)
          ::Metanorma::Document::ClauseTypes.default.type_for(
            title, language: document_language, languages: ["en"],
          )
        end
      end
    end
  end
end
