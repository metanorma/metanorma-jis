# frozen_string_literal: true

require "yaml"

module Metanorma
  module Jis
    module Docx
      # Resolve the layouts for a Model::Cover.
      class TemplateRouter
        Paths = Data.define(:cover, :body, :companions, :cover_layout,
                            :cover_title)
        ROUTES = YAML.safe_load_file(
          File.join(StyleMapping::DATA_DIR, "doctype_overrides.yml"),
          aliases: true,
        ).freeze

        def self.route(cover, fallback: nil)
          route = configuration(cover.routing_doctype, fallback)
          key = route.fetch("cover")
          Paths.new(
            cover: StyleMapping.template_path(key),
            cover_layout: File.join(StyleMapping::DATA_DIR, "covers",
                                    "#{key}.xml"),
            cover_title: route.fetch("cover_title"),
            body: StyleMapping.template_path(body_key(route, cover)),
            companions: companions(route),
          )
        end

        def self.configuration(doctype, fallback)
          ROUTES.fetch(doctype) do
            raise Errors::UnknownDoctypeError, doctype.inspect unless fallback

            ROUTES.fetch(fallback)
          end
        end
        private_class_method :configuration

        def self.companions(route)
          route.fetch("companions").map do |key|
            StyleMapping.template_path(key)
          end
        end
        private_class_method :companions

        def self.body_key(route, cover)
          direction = cover.international_direction?
          route.dig("by_international_direction", direction) ||
            route.dig("by_alignment", cover.intl_alignment.to_s) ||
            route.fetch("body")
        end
        private_class_method :body_key
      end
    end
  end
end
