

module IsoDoc
  module Jis
    # Minimal xref host. The old HtmlConvert doubled as the object handed
    # to Xref.new; it carries the flavor's helper overrides but renders
    # no output.
    class XrefHost < IsoDoc::Iso::WordConvert
      def initialize(options)
        @libdir = File.dirname(__FILE__)
        super
      end

      include BaseConvert
      include Init
    end
  end
end
