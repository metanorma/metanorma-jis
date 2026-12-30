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
          select_template(model.cover) if @route_amendments
          doc = create_document
          template_section = doc.model.body.section_properties
          visit_root(model, doc)
          save_document(doc.model, output_path)
        ensure
          # The cached template is reused on the next conversion.
          doc.model.body.section_properties = template_section if doc
        end

        private

        def select_template(cover)
          path = if cover&.amendment?
                   TemplateRouter.route(cover).body
                 else
                   StyleMapping.template_path(:jis)
                 end
          @template_root = nil if @template_path != path
          @template_path = path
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
          unless @template_path && File.exist?(@template_path)
            raise Errors::MissingTemplateError,
                  "template not found at #{@template_path.inspect}"
          end
          @template_root ||= Uniword.load(@template_path).tap do |template|
            @resolver = resolver.for_template(template)
          end
          root = @template_root
          if root.body
            root.body.paragraphs.clear
            root.body.tables.clear
            root.body.structured_document_tags.clear
            root.body.bookmark_starts.clear
            root.body.bookmark_ends.clear
            root.body.element_order = [] if root.body.element_order
          end
          Uniword::Builder::DocumentBuilder.new(root,
                                                allocator: root.allocator)
        end

        def visit_root(model, doc)
          render_cover(model, doc)
          doc.page_break if model.cover
          render_body(model, doc)
        end

        def render_cover(model, doc)
          return unless model.cover

          cover = CoverRenderer.new(@resolver)
          cover.render(model.cover, doc)
        end

        def render_body(model, doc)
          if model.cover&.amendment?
            opening = Renderers::AmendmentOpeningRenderer.new(
              doc: doc, resolver: @resolver,
            )
            opening.render(model.cover)
          end
          sections = SectionManager.new(doc)
          walker = Walker.new(doc: doc, resolver: @resolver,
                              language: model.cover&.language,
                              section_manager: sections)
          walk_sections(model, walker)
          sections.finish
        end

        def walk_sections(model, walker)
          walk_sections_container(model, walker)
          walk_annexes(model, walker)
        end

        def walk_preface(model, walker)
          preface = model.preface
          return unless preface

          registry = Renderers::Registry.new(doc: walker.registry,
                                             resolver: @resolver)
          begin
            registry.render(preface)
          rescue StandardError
            nil
          end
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
