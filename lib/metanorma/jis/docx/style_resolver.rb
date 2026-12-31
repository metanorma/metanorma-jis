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
          styles = template.styles_configuration.styles
          paragraphs = ids_by_name(styles.select(&:paragraph_style?))
          characters = ids_by_name(styles.select(&:character_style?))
          local = {
            "paragraph_styles" => local_styles("paragraph", paragraphs),
            "character_styles" => local_styles("character", characters),
          }
          self.class.new(mapping.merge(local), ids: paragraphs)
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

        def local_styles(type, ids)
          names = mapping.fetch("#{type}_style_names", {})
          mapping.fetch("#{type}_styles")
            .merge(names.transform_values { |name| ids[name] })
        end

        def ids_by_name(styles)
          styles.to_h { |style| [style.name&.val, style.styleId] }
        end
      end
    end
  end
end
