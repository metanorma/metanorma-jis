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
          paths = route(model.cover)
          @template_path = @override || paths&.body ||
            StyleMapping.template_path
          doc = create_document
          render(model, doc, paths)
          save_document(doc.model, output_path)
        end

        private

        def route(cover)
          return unless cover

          # Inherited ISO doctypes without a JIS variant use the standard cover.
          TemplateRouter.route(cover, fallback: "japanese-industrial-standard")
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
                              language: model.cover&.language,
                              section_manager: sections)
          render_front(model, paths, doc, walker, sections) if paths
          render_body(model, doc, walker)
          render_back_matter(model, paths, walker, sections)
          sections.finish
        end

        def render_front(model, paths, doc, walker, sections)
          # The cover layout closes each of its own faces.
          CoverRenderer.new(resolver).render(model.cover, doc, paths)
          sections.furnish_cover(Uniword.load(paths.cover))
          nodes = front_matter(model)
          # An empty section would leave a blank page before the body.
          sections.start_part(:front_matter) if nodes.any?
          nodes.each { |node| walker.walk(node) }
          sections.start_part(:body)
        end

        def front_matter(model)
          front = model.preface || model
          [front.foreword, front.introduction].compact
        end

        def render_body(model, doc, walker)
          if model.cover&.amendment?
            Renderers::AmendmentOpeningRenderer.new(doc: doc,
                                                    resolver: resolver)
              .render(model.cover)
          end
          walker.walk(model.sections)
        end

        def companion_layouts(paths)
          Array(paths&.companions).to_h do |path|
            [File.basename(path, ".docx").to_sym, path]
          end
        end

        def render_back_matter(model, paths, walker, sections)
          layouts = companion_layouts(paths)
          commentary, annexes = partition_annexes(model, layouts)
          annexes.each { |annex| walker.walk(annex) }
          companions = { commentary: commentary + Array(model.commentary),
                         index: Array(model.indexsect) + Array(model.index) }
          render_companions(companions, layouts, walker, sections)
        end

        def partition_annexes(model, layouts)
          # Keep annexes in the body for routes without a commentary template.
          Array(model.annex).partition do |annex|
            layouts.key?(:commentary) && annex.commentary
          end
        end

        def render_companions(companions, layouts, walker, sections)
          layouts.each do |kind, path|
            nodes = companions.fetch(kind)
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
