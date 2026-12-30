# frozen_string_literal: true

require "uniword"

module Metanorma
  module Jis
    module Docx
      # Render into a fresh body package so that styles and relationships
      # always belong to the current document's routed template.
      class Adapter
        attr_reader :resolver, :template_path

        def initialize(template: :jis, template_path: nil)
          @override = template_path
          # :jis, the default, leaves the choice to TemplateRouter.
          @override ||= StyleMapping.template_path(template) if template != :jis
          @template_path = @override || StyleMapping.template_path
          @resolver = StyleResolver.new
        end

        def convert(xml_input, output_path)
          model = Model::Root.from_xml(read_source(xml_input))
          paths = TemplateRouter.route(model.cover) if model.cover
          @template_path = @override || paths&.body ||
            StyleMapping.template_path
          doc = create_document
          render(model, doc, paths)
          save_document(doc.model, output_path)
        end

        private

        def read_source(source)
          case source
          when String
            File.exist?(source) ? File.read(source, encoding: "utf-8") : source
          else
            source.to_s
          end
        end

        def create_document
          unless File.exist?(@template_path)
            raise Errors::MissingTemplateError,
                  "template not found at #{@template_path.inspect}"
          end
          doc = Uniword::Builder::DocumentBuilder.from_file(@template_path)
          @resolver = StyleResolver.new.for_template(doc.model)
          doc
        end

        def render(model, doc, paths)
          sections = SectionManager.new(doc)
          Uniword::Builder::DocumentBuilder.clear_body_content(doc.model.body)
          walker = Walker.new(doc: doc, resolver: resolver,
                              section_manager: sections)
          render_front(model, paths, doc, walker, sections) if paths
          render_body(model, doc, walker)
          render_companions(model, paths, walker, sections) if paths
          sections.finish
        end

        def render_front(model, paths, doc, walker, sections)
          sections.start_part(:cover, Uniword.load(paths.cover))
          CoverRenderer.new(resolver).render(model.cover, doc)
          sections.start_part(:front_matter)
          front = model.preface || model
          walker.walk(front.foreword)
          walker.walk(front.introduction)
          sections.start_part(:body)
        end

        def render_body(model, doc, walker)
          if model.cover&.amendment?
            Renderers::AmendmentOpeningRenderer.new(doc: doc,
                                                    resolver: resolver)
              .render(model.cover)
          end
          walker.walk(model.sections)
          Array(model.annex).each { |annex| walker.walk(annex) }
        end

        def render_companions(model, paths, walker, sections)
          companions = { commentary: model.commentary, index: model.index }
          paths.companions.each do |path|
            kind = File.basename(path, ".docx").to_sym
            nodes = Array(companions.fetch(kind))
            next if nodes.empty?

            sections.start_part(kind, Uniword.load(path))
            nodes.each { |node| walker.walk(node) }
          end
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
