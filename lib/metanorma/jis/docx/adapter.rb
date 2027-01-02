# frozen_string_literal: true

require "uniword"

module Metanorma
  module Jis
    module Docx
      # Converts a JIS presentation XML to DOCX via Uniword. Mirrors
      # IsoDoc::Iso::Docx::Adapter:
      #
      #   metanorma-jis model → Adapter → Uniword builders → DOCX
      #
      # The Adapter loads a template DOCX via Uniword.load, clears the
      # body, walks the typed model via Renderers::Registry, and saves
      # via DocumentWriter.
      class Adapter
        attr_reader :resolver, :template_path

        def initialize(template: :jis, template_path: nil)
          @route_amendments = template_path.nil? && template == :jis
          @template_path = template_path || StyleMapping.template_path(template)
          @resolver = StyleResolver.new
        end

        def convert(xml_input, output_path)
          model = parse_xml(xml_input)
          route = select_template(model.cover)
          doc = create_document
          # Read the template's section layouts before clearing its body.
          sections = SectionManager.new(doc, cover: model.cover)
          Uniword::Builder::DocumentBuilder.clear_body_content(doc.model.body)
          visit_root(model, doc, route, sections)
          sections.finish
          save_document(doc.model, output_path)
        end

        private

        def select_template(cover)
          # Inherited ISO doctypes without a JIS variant use the standard cover.
          if cover
            route = TemplateRouter.route(
              cover, fallback: "japanese-industrial-standard"
            )
          end
          return route unless @route_amendments

          @template_path =
            cover&.amendment? ? route.body : StyleMapping.template_path
          route
        end

        def parse_xml(source)
          xml = read_source(source)
          Model::Root.from_xml(xml)
        end

        def read_source(source)
          case source
          when String
            File.exist?(source) ? File.read(source, encoding: "utf-8") : source
          else
            source.to_s
          end
        end

        def create_document
          root = load_template
          Uniword::Builder::DocumentBuilder.new(root, allocator: root.allocator)
        end

        def load_template
          unless @template_path && File.exist?(@template_path)
            raise Errors::MissingTemplateError,
                  "template not found at #{@template_path.inspect}"
          end
          # Section parts and document properties belong to one conversion.
          Uniword.load(@template_path).tap do |template|
            @resolver = resolver.for_template(template)
          end
        end

        def visit_root(model, doc, route, sections)
          render_cover(model, doc, route)
          walker = Walker.new(doc: doc, resolver: @resolver,
                              language: model.cover&.language,
                              footnotes: model.fmt_footnote_container,
                              section_manager: sections)
          walk_preface(model, walker, doc, sections)
          walk_body(model, doc, walker, sections)
          walk_commentary(model, route, walker, sections)
          walk_group(model.index_sections, :index, walker, sections)
        end

        # The JDT cover layout brings its own section breaks.
        def render_cover(model, doc, route)
          return unless route

          CoverRenderer.new(@resolver).render(
            model.cover, doc, route, boilerplate: model.boilerplate
          )
        end

        def walk_preface(model, walker, doc, sections)
          return unless model.front_matter?

          sections.start(:preface)
          Renderers::PrefaceRenderer.new(
            doc: doc, resolver: @resolver, registry: walker.registry,
          ).render(model)
          # PrefaceRenderer leaves a root-level introduction to the caller.
          walker.walk(model.introduction) unless model.preface&.introduction
        end

        def walk_commentary(model, route, walker, sections)
          layout = StyleMapping.template_path(:commentary)
          return if route && !route.companions.include?(layout)

          nodes = model.commentary_sections
          return if nodes.empty?

          sections.start(:commentary)
          nodes.each { |node| walker.registry.render(node, cover: model.cover) }
        end

        def walk_group(nodes, layout, walker, sections)
          return if nodes.empty?

          sections.start(layout)
          nodes.each { |node| walker.walk(node) }
        end

        def walk_body(model, doc, walker, sections)
          nodes = model.body_nodes
          amendment = model.cover&.amendment?
          return if nodes.empty? && !amendment

          sections.start(:body)
          render_amendment(model.cover, doc) if amendment
          nodes.each { |node| walker.walk(node) }
        end

        def render_amendment(cover, doc)
          Renderers::AmendmentOpeningRenderer.new(doc: doc, resolver: @resolver)
            .render(cover)
        end

        def save_document(model, output_path)
          Uniword::DocumentWriter.new(model).save(output_path)
        rescue StandardError => e
          warn "[metanorma-jis] DOCX save failed: #{e.message}"
          raise
        end
      end
    end
  end
end
