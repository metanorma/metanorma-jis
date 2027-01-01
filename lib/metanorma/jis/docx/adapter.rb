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
          template_section = doc.model.body.section_properties
          visit_root(model, doc, route)
          save_document(doc.model, output_path)
        ensure
          # The cached template is reused on the next conversion.
          doc.model.body.section_properties = template_section if doc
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

          path = cover&.amendment? ? route.body : StyleMapping.template_path
          @template_root = nil if @template_path != path
          @template_path = path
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
          root = @template_root ||= load_template
          Uniword::Builder::DocumentBuilder.clear_body_content(root.body)
          Uniword::Builder::DocumentBuilder.new(root, allocator: root.allocator)
        end

        def load_template
          unless @template_path && File.exist?(@template_path)
            raise Errors::MissingTemplateError,
                  "template not found at #{@template_path.inspect}"
          end
          Uniword.load(@template_path).tap do |template|
            @resolver = resolver.for_template(template)
          end
        end

        def visit_root(model, doc, route)
          CoverRenderer.new(@resolver).render(
            model.cover, doc, route, boilerplate: model.boilerplate
          )
          render_body(model, doc)
        end

        def render_body(model, doc)
          sections = SectionManager.new(doc)
          walker = Walker.new(doc: doc, resolver: @resolver,
                              language: model.cover&.language,
                              section_manager: sections)
          walk_preface(model, walker, doc)
          render_amendment_opening(model.cover, doc) if model.cover&.amendment?
          walk_sections(model, walker)
          sections.finish
        end

        def render_amendment_opening(cover, doc)
          opening = Renderers::AmendmentOpeningRenderer.new(
            doc: doc, resolver: @resolver,
          )
          opening.render(cover)
        end

        def walk_sections(model, walker)
          walk_sections_container(model, walker)
          walk_annexes(model, walker)
          Array(model.bibliography&.references).each do |section|
            walker.walk(section)
          end
        end

        def walk_preface(model, walker, doc)
          renderer = Renderers::PrefaceRenderer.new(
            doc: doc, resolver: @resolver, registry: walker.registry,
          )
          renderer.render(model)
        end

        def walk_sections_container(model, walker)
          sections = model.sections
          return unless sections

          walker.walk(sections)
        end

        def walk_annexes(model, walker)
          Array(model.annex).each { |annex| walker.walk(annex) }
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
