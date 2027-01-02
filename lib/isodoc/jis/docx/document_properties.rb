# frozen_string_literal: true

require "yaml"
require "metanorma/jis/docx"

module IsoDoc
  module Jis
    module Docx
      # Ordered custom properties for the JDT2026 main document.
      class DocumentProperties
        CONFIG = YAML.safe_load_file(
          File.join(Metanorma::Jis::Docx::StyleMapping::DATA_DIR,
                    "document_properties.yml"),
        ).freeze

        def initialize(cover)
          @cover = cover
        end

        def to_a
          types = CONFIG.fetch("document_types")
          properties = [
            ["JIS_文書区分", "本文"],
            ["JIS_文書種別", types.fetch(@cover.routing_doctype)],
          ]
          properties.concat(number_properties)
          if @cover.amendment? && @cover.amendment_number
            properties << ["JIS_追補番号", @cover.amendment_number]
          end
          properties + CONFIG.fetch("versions").to_a
        end

        private

        # The dated identifier preserves the division and part omitted from
        # docnumber. An amendment identifies the standard it updates.
        def standard_identifier
          base = @cover.parent_docidentifier if @cover.amendment?
          base || @cover.docidentifier || @cover.docnumber
        end

        def number_properties
          identifier = standard_identifier
          return [] unless identifier

          number, year = identifier.delete_prefix("JIS ").split(/[:：]/, 2)
          year = year&.delete_suffix("(E)")
          year ||= @cover.year unless @cover.amendment?
          properties = [["JIS_規格番号", "JIS #{number}"]]
          properties << ["規格番号", "#{number}：#{year}"] if year
          properties
        end
      end
    end
  end
end
