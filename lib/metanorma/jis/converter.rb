require "asciidoctor"
require "metanorma-iso"

module Metanorma
  module Jis
    class Converter < Iso::Converter
      XML_ROOT_TAG = "jis-standard".freeze
      XML_NAMESPACE = "https://www.metanorma.org/ns/jis".freeze

      # Registration side effect: Asciidoctor resolves the converter
      # for the `backend: :jis` document attribute through the global
      # registry built here, before this class is ever referenced by
      # name. lib/metanorma-jis.rb force-loads this file for that
      # reason; see the comment there.
      register_for "jis"

      def init_i18n(node)
        node.attr("language") or node.set_attr("language", "ja")
        node.attr("language") == "jp" and node.set_attr("language", "ja")
        super
      end

      def init_metadata(node)
        super
        @default_doctype = "japanese-industrial-standard"
      end

      def init_processing(node)
        super
        @normalize_notation = node.attr("jis-normalize-notation") &&
          node.attr("jis-normalize-notation") != "false"
      end

      def inline_quoted(node)
        quoted = super
        return quoted unless node.role == "deviation"

        noko do |xml|
          xml.underline(style: "dotted", type: "deviation") do |span|
            span << quoted
          end
        end
      end

      def para_attrs(node)
        super.merge(deviation: node.attributes["deviation"]).compact
      end

      def table_attrs(node)
        super.merge(deviation: node.attributes["deviation"])
      end

      def ol_attrs(node)
        ret = super
        ret.delete(:type)
        ret
      end

      def section_attributes(node)
        ret = super
        if node.attr("style") == "appendix" && node.level == 1 &&
            node.option?("commentary")
          ret[:commentary] = true
          node.set_attr("obligation", "informative")
        end
        ret
      end

      def example_attrs(node)
        attr_code(id_unnum_attrs(node).merge(keep_attrs(node))
          .merge("keep-separate": node.attr("keep-separate")))
      end

      def document_scheme(node)
        node.attr("document-scheme")
      end

      # HTML comes from the document-model engine (metanorma-core); the old
      # IsoDoc HTML converter is removed.
      def html_converter(node)
        Metanorma::Core::Isodoc.create(
          :jis, presxml: false, html_engine: :document,
                lang: node&.attr("language") || "en",
                script: (node && html_extract_attributes(node)[:script]) ||
                  "Latn",
                fonts: document_fonts(node)
        )
      end

      def docx_converter(_node)
        ::Metanorma::Jis::Docx::Adapter.new
      end

      def pdf_converter(node)
        return if node.attr("no-pdf")

        if node.nil?
          IsoDoc::Jis::PdfConvert.new({})
        else
          IsoDoc::Jis::PdfConvert.new(pdf_extract_attributes(node))
        end
      end

      def presentation_xml_converter(node)
        if node.nil?
          IsoDoc::Jis::PresentationXMLConvert.new({})
        else
          IsoDoc::Jis::PresentationXMLConvert
            .new(doc_extract_attributes(node)
            .merge(output_formats: ::Metanorma::Jis::Processor.new
            .output_formats))
        end
      end

      include Front
      include Log
    end
  end
end
