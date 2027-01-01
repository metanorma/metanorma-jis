require "metanorma-iso"

module Metanorma
  module Jis
    def self.units_prefix(language)
      %w[ja jp].include?(language.to_s) ? "単位　" : "Units "
    end

    autoload :Converter, "metanorma/jis/converter"
    autoload :Cleanup, "metanorma/jis/cleanup"
    autoload :Validate, "metanorma/jis/validate"
    autoload :Processor, "metanorma/jis/processor"
    autoload :Front, "metanorma/jis/front"
    autoload :Log, "metanorma/jis/log"
    autoload :Rules, "metanorma/jis/rules"
    autoload :Document, "metanorma/jis/document"
    autoload :Docx, "metanorma/jis/docx"
    autoload :CitationStyle, "metanorma/jis/citation_style"
    autoload :JisElements, "metanorma/jis/jis_elements"
    autoload :VERSION, "metanorma/jis/version"
  end
end
