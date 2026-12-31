require "metanorma/processor"

module Metanorma
  module Jis
    class Processor < Metanorma::Processor
      # :doc and :docx share one target, and compile runs formats in parallel.
      DOCX_LOCK = Mutex.new

      def initialize # rubocop:disable Lint/MissingSuper
        @short = :jis
        @input_format = :asciidoc
        @asciidoctor_backend = :jis
      end

      def output_formats
        super.merge(
          html: "html",
          pdf: "pdf",
          doc: "docx",
          docx: "docx",
        )
      end

      def fonts_manifest
        {
          "STIX Two Math" => nil,
          "IPAexGothic" => nil,
          "IPAexMincho" => nil,
          "MS Mincho" => nil,
          "MS Gothic" => nil,
          "Courier New" => nil,
          "Cambria Math" => nil,
          "Times New Roman" => nil,
          "Arial" => nil,
        }
      end

      def version
        "Metanorma::Jis #{Metanorma::Jis::VERSION}"
      end

      def use_presentation_xml(ext)
        return true if %i[doc docx].include?(ext)

        super
      end

      def output(xml, inname, outname, format, options = {})
        options_preprocess(options)
        case format
        when :html
          fonts = { body: options[:bodyfont], header: options[:headerfont],
                    monospace: options[:monospacefont] }.compact
          Metanorma::Core::Isodoc.create(
            :jis, presxml: false, html_engine: :document,
                  lang: options[:language] || "en",
                  script: options[:script] || "Latn",
                  fonts: fonts.empty? ? nil : fonts
          ).convert(inname, xml, nil, outname)
        when :doc, :docx
          # The compile's pooled path passes xml=nil with the presentation
          # XML path as inname (IsoDoc convention: read it yourself); the
          # Adapter takes content, so bridge the two here.
          content = xml || File.read(inname, encoding: "utf-8")
          output_docx(content, outname)
        when :pdf
          Metanorma::Jis::PdfConvert.new(options)
            .convert(inname, xml, nil, outname)
        when :presentation
          Metanorma::Jis::Presentation::XMLConvert.new(options)
            .convert(inname, xml, nil, outname)
        else
          super
        end
      end

      private

      # :doc is another name for :docx. A .doc name would make Uniword write
      # MHTML, so the DOCX package always gets a .docx name.
      def output_docx(content, outname)
        target = outname.sub(/\.(doc|mht|mhtml)\z/i, ".docx")
        DOCX_LOCK.synchronize do
          ::Metanorma::Jis::Docx::Adapter.new.convert(content, target)
        end
      end
    end
  end
end
