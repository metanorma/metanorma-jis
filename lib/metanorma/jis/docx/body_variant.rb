# frozen_string_literal: true

module Metanorma
  module Jis
    module Docx
      # Both JDT2019 variants retain JDT_本文's two section layouts, including
      # the odd-page body restart. Only the styles and contents differ.
      class BodyVariant
        Wml = Uniword::Wordprocessingml
        MOD = StyleMapping.template_path(:"body-mod")
        NO_INTL = StyleMapping.template_path(:"body-amd-no-intl")

        def self.template_path(body)
          return body if body && body != StyleMapping.template_path(:body)

          StyleMapping.template_path
        end

        def initialize(path)
          @path = path
        end

        def base_path
          [MOD, NO_INTL].include?(@path) ? StyleMapping.template_path : @path
        end

        def contents? = @path != NO_INTL

        # JDT_本文_MOD links the annex heading and body paragraph to
        # character styles with the same run formatting.
        def apply_styles(styles)
          return unless @path == MOD

          %w[附属書見出し 段落].each do |name|
            paragraph = styles.style_by_name(name)
            character = linked_character(paragraph)
            paragraph.link = Wml::Link.new(val: character.styleId)
            styles.add_style(character)
          end
        end

        private

        def linked_character(paragraph)
          Wml::Style.new(
            type: "character", styleId: "#{paragraph.styleId}Char",
            customStyle: true, rPr: paragraph.rPr,
            name: Wml::StyleName.new(val: "#{paragraph.name.val} (文字)"),
            link: Wml::Link.new(val: paragraph.styleId)
          )
        end
      end
    end
  end
end
