# frozen_string_literal: true

module Metanorma
  module Jis
    module Docx
      module Renderers
        # Base module for all JIS renderers. Provides shared access to the
        # Uniword DocumentBuilder (passed as :doc to the constructor) and
        # the StyleResolver (passed as :resolver). No global state.
        # Renderers expose a single #render(node) entry point that emits
        # Uniword builders into the doc.
        module Base
          attr_reader :doc, :resolver, :context

          def initialize(doc:, resolver:, context: nil, registry: nil)
            @doc = doc
            @resolver = resolver
            @context = context
            @registry = registry
          end

          # Render a model node into the doc. Subclasses override this.
          def render(_node); raise NotImplementedError; end

          protected

          def paragraph(node, style)
            para = Uniword::Builder::ParagraphBuilder.new(
              allocator: registry.allocator,
            )
            para.style = resolver.paragraph_style(style)
            registry.inline_renderer.render(node, para)
            para
          end

          def registry
            @registry ||= Registry.new(doc: doc, resolver: resolver)
          end

          def units_notes(node)
            Array(node.note).select { |note| note.type_attr == "units" }
          end

          def render_unit(note)
            value = Metanorma::Document::PlainText.call(note.content)
            prefix = Metanorma::Jis.units_prefix(registry.language)
            para = build_paragraph("#{prefix}#{value}",
                                   style: resolver.paragraph_style(:units))
            para.align = :right
            doc << para
          end

          def build_paragraph(text, style:)
            para = Uniword::Builder::ParagraphBuilder.new
            para.style = style
            run = Uniword::Builder::RunBuilder.new
            run.text(text.to_s)
            para << run
            para
          end

          def build_run(text)
            run = Uniword::Builder::RunBuilder.new
            run.text(text.to_s)
            run
          end
        end
      end
    end
  end
end
