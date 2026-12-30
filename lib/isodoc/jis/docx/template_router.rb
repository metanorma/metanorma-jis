# frozen_string_literal: true

require "yaml"

module Metanorma
  module Jis
    module Docx
      # Resolve the JDT2026 layouts for a Model::Cover.
      class TemplateRouter
        Paths = Data.define(:cover, :body, :companions)
        ROUTES = YAML.safe_load_file(
          File.join(StyleMapping::DATA_DIR, "doctype_overrides.yml"),
          aliases: true,
        ).freeze

        def self.route(cover)
          route = ROUTES.fetch(cover.doctype) do
            raise Errors::UnknownDoctypeError, cover.doctype.inspect
          end
          Paths.new(
            cover: StyleMapping.template_path(route.fetch("cover")),
            body: StyleMapping.template_path(body_key(route, cover)),
            companions: route.fetch("companions").map do |key|
              StyleMapping.template_path(key)
            end,
          )
        end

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
