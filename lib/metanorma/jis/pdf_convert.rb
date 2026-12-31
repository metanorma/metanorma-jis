module Metanorma
  module Jis
    class PdfConvert < IsoDoc::XslfoPdfConvert
      def presentation_xml_converter
        Presentation::XMLConvert.new(language: @lang, script: @script)
      end

      def initialize(options)
        @libdir = File.expand_path("../../isodoc/jis", __dir__)
        super
      end

      def pdf_stylesheet(_docxml)
        "jis.international-standard.xsl"
      end
    end
  end
end
