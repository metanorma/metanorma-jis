# frozen_string_literal: true

module Metanorma
  module Jis::Document
    module Metadata
      autoload :JisBasedOnAssociationStandard,
               "#{__dir__}/metadata/jis_based_on_association_standard"
      autoload :JisDrafter, "#{__dir__}/metadata/jis_drafter"
      autoload :JisPatent, "#{__dir__}/metadata/jis_patent"
      autoload :JisPart, "#{__dir__}/metadata/jis_part"
      autoload :JisParts, "#{__dir__}/metadata/jis_parts"
      autoload :JisBibDataExtensionType,
               "#{__dir__}/metadata/jis_bib_data_extension_type"
      autoload :JisBibliographicItem,
               "#{__dir__}/metadata/jis_bibliographic_item"
    end
  end
end
