

module Metanorma
  module Jis
    module Presentation
    # Minimal xref host. The old HtmlConvert doubled as the object handed
    # to Xref.new; it carries the flavor's helper overrides but renders
    # no output.
    class XrefHost < Metanorma::Presentation::Convert
      def initialize(options)
        @libdir = File.dirname(__FILE__)
        super
      end

      include Metanorma::Iso::Presentation::BaseConvert
      include Metanorma::Iso::Presentation::Init
      include BaseConvert
      include Init
    end
  end
end
end
