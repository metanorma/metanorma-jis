# frozen_string_literal: true

module Metanorma
  module Jis
    module Docx
      # Resolves semantic style keys to DOCX styleIds. Strict: raises
      # UnknownStyleError on miss.
      class StyleResolver
        attr_reader :mapping

        def initialize(mapping_data = StyleMapping.load_mapping, ids: {})
          @mapping = mapping_data
          @ids = ids
        end

        # A styleId is local to its template. For instance, ae is a group
        # heading in JDT2026 commentary and a caption in the bundled DOCX.
        def for_template(template)
          ids = paragraph_ids(template)
          names = mapping.fetch("paragraph_style_names", {})
          overrides = names.transform_values { |name| ids[name] }
          paragraphs = mapping.fetch("paragraph_styles").merge(overrides)
          self.class.new(mapping.merge("paragraph_styles" => paragraphs),
                         ids: ids)
        end

        def paragraph_style_by_name(name)
          @ids.fetch(name) do
            raise Errors::UnknownStyleError,
                  "no paragraph style named #{name.inspect}"
          end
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

        def paragraph_ids(template)
          template.styles_configuration.styles.select(&:paragraph_style?)
            .to_h { |style| [style.name&.val, style.styleId] }
        end
      end
    end
  end
end
