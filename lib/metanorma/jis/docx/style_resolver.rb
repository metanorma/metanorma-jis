# frozen_string_literal: true

module Metanorma
  module Jis
    module Docx
      # Resolves semantic style keys to DOCX styleIds. Strict: raises
      # UnknownStyleError on miss.
      class StyleResolver
        attr_reader :mapping

        def initialize(mapping_data = StyleMapping.load_mapping)
          @mapping = mapping_data
        end

        # A styleId is local to its template. For instance, ae is a group
        # heading in JDT2026 commentary and a caption in the bundled DOCX.
        def for_template(template)
          styles = template.styles_configuration.styles.group_by(&:type)
          bound = mapping.merge(
            "paragraph_styles" => template_styles(styles, "paragraph"),
            "character_styles" => template_styles(styles, "character"),
          )
          self.class.new(bound)
        end

        def paragraph_style(key)
          style = @mapping["paragraph_styles"][key.to_s]
          if style.nil? || style == "TODO"
            raise Errors::UnknownStyleError,
                  "no paragraph_style mapping for #{key.inspect}"
          end
          style
        end

        def lookup(key)
          style = @mapping["paragraph_styles"][key.to_s] ||
                  @mapping["character_styles"][key.to_s]
          (style.nil? || style == "TODO") ? nil : style
        end

        private

        def template_styles(styles, type)
          ids = styles.fetch(type, []).to_h do |style|
            [style.name&.val, style.styleId]
          end
          names = mapping.fetch("#{type}_style_names", {})
          overrides = names.transform_values { |name| ids[name] }
          mapping.fetch("#{type}_styles").merge(overrides)
        end
      end
    end
  end
end
