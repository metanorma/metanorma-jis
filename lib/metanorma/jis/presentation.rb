require "metanorma/presentation"
require "metanorma-iso"

module Metanorma
  module Jis
    module Presentation
      autoload :BaseConvert, "metanorma/jis/presentation/base_convert"
      autoload :XrefHost, "metanorma/jis/presentation/xref_host"
      autoload :PresentationSection,
               "metanorma/jis/presentation/presentation_section"
      autoload :PresentationList, "metanorma/jis/presentation/presentation_list"
      autoload :PresentationTable,
               "metanorma/jis/presentation/presentation_table"
      autoload :XMLConvert,
               "metanorma/jis/presentation/presentation_xml_convert"
      autoload :Metadata, "metanorma/jis/presentation/metadata"
      autoload :Xref, "metanorma/jis/presentation/xref"
      autoload :Init, "metanorma/jis/presentation/init"
    end
    autoload :I18n, "metanorma/jis/i18n"
    autoload :PdfConvert, "metanorma/jis/pdf_convert"
    autoload :Docx, "metanorma/jis/docx"
  end
end
