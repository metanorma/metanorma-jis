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
          sections = SectionManager.new(doc, cover: model.cover)
          clear_body(doc.model.body)
          visit_root(model, doc, sections)
          sections.finish
          save_document(doc.model, output_path)
        end

        private

        def select_template(cover)
          @template_path = if cover&.amendment?
                             TemplateRouter.route(cover).body
                           else
                             StyleMapping.template_path(:jis)
                           end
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
          # Section parts and document properties belong to one conversion.
          root = Uniword.load(@template_path)
          @resolver = resolver.for_template(root)
          Uniword::Builder::DocumentBuilder.new(root, allocator: root.allocator)
        end

        def clear_body(body)
          body.paragraphs.clear
          body.tables.clear
          body.structured_document_tags.clear
          body.bookmark_starts.clear
          body.bookmark_ends.clear
          body.element_order = []
        end

        def visit_root(model, doc, sections)
          walker = Walker.new(doc: doc, resolver: @resolver,
                              section_manager: sections)
          if model.cover
            sections.start(:cover)
            CoverRenderer.new(@resolver).render(model.cover, doc)
          end
          walk_preface(model, walker, sections)
          walk_body(model, doc, walker, sections)
          walk_back_matter(model, walker, sections)
        end

        def walk_preface(model, walker, sections)
          preface = model.preface
          nodes = [preface&.foreword || model.foreword, *preface&.clause,
                   preface&.introduction || model.introduction].compact
          return if nodes.empty?

          sections.start(:preface)
          nodes.each { |node| walker.walk(node) }
        end

        def walk_body(model, doc, walker, sections)
          nodes = [model.sections, *model.body_annexes].compact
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

        def walk_back_matter(model, walker, sections)
          commentary = model.commentary_sections
          if commentary.any?
            sections.start(:commentary)
            commentary.each { |node| walker.walk(node) }
          end
          return unless model.index

          sections.start(:index)
          walker.walk(model.index)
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
