module IsoDoc
  module Jis
    class PdfConvert < IsoDoc::XslfoPdfConvert
      def initialize(options)
        @libdir = File.dirname(__FILE__)
        super
      end

      def pdf_stylesheet(_docxml)
        "jis.international-standard.xsl"
      end

      # The PDF stylesheet prints the paragraph contents verbatim. Prefix
      # the first paragraph only in the private copy passed to mn2pdf.
      def convert_init(file, input_filename, debug)
        docxml, filename, dir = super
        prefix = Metanorma::Jis.units_prefix(@lang)
        docxml.xpath(ns("//note[@type='units']/p[1]")).each do |para|
          para.children.first&.previous = prefix
        end
        [docxml, filename, dir]
      end
    end
  end
end
