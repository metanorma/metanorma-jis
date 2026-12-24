

module IsoDoc
  module Jis
    # Minimal xref host. The old HtmlConvert doubled as the object handed
    # to Xref.new; it carries the flavor's helper overrides but renders
    # no output.
    class XrefHost < IsoDoc::Convert
      def initialize(options)
        @libdir = File.dirname(__FILE__)
        super
      end

      include IsoDoc::Iso::BaseConvert
      include IsoDoc::Iso::Init
      include BaseConvert
      include Init
    end
  end
end
