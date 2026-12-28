# frozen_string_literal: true

module Metanorma
  module Jis::Document
    module Metadata
      autoload :JisBasedOnAssociationStandard,
               "#{__dir__}/metadata/jis_based_on_association_standard"
      autoload :JisDrafter, "#{__dir__}/metadata/jis_drafter"
      autoload :JisBibDataExtensionType,
               "#{__dir__}/metadata/jis_bib_data_extension_type"
      autoload :JisBibliographicItem,
               "#{__dir__}/metadata/jis_bibliographic_item"
    end
  end
end
