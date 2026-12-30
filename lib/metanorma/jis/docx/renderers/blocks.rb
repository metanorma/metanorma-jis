# frozen_string_literal: true

module Metanorma
  module Jis
    module Docx
      module Renderers
        # Block renderers for note, example, admonition, figure, formula,
        # sourcecode, quote, definition list, page break, horizontal rule.
        # Each one wraps content with the JIS style for that block type.

        class NoteRenderer
          include Base
          def render(node)
            para = build_paragraph("注記　#{text_of(node)}", style: note_style_id)
            doc << para
          end

          def note_style_id = resolver.lookup(:note) || body_style_id

          # NoteBlock carries its paragraphs under +content+, unlike
          # Example/Admonition/Quote which use +paragraphs+.
          def text_of(node)
            Array(node.content).map { |p| Array(p.text).join }.join
          end
        end

        class ExampleRenderer
          include Base
          def render(node)
            para = build_paragraph("例　#{text_of(node)}", style: example_style_id)
            doc << para
          end

          def example_style_id = resolver.lookup(:example) || body_style_id

          def text_of(node)
            Array(node.paragraphs).map { |p| Array(p.text).join }.join
          end
        end

        class AdmonitionRenderer
          include Base
          def render(node)
            label = node.type ? "#{node.type.upcase}　" : ""
            para = build_paragraph("#{label}#{text_of(node)}",
                                   style: body_style_id)
            doc << para
          end
          def text_of(node)
            Array(node.paragraphs).map { |p| Array(p.text).join }.join
          end
        end

        class FigureRenderer
          include Base
          def render(node)
            name = node.fmt_name
            if name
              title = build_paragraph(Array(name.text).join,
                                      style: figure_title_style_id)
              doc << title
            end
            return unless node.image

            doc << build_paragraph("[image]", style: body_style_id)
          end
          def figure_title_style_id = resolver.lookup(:figure_title) || "af"
        end

        class FormulaRenderer
          include Base
          def render(node)
            doc << build_paragraph(formula_text(node.stem),
                                   style: body_style_id)
          end

          private

          # The source notation if there is one, else the MathML characters.
          def formula_text(stem)
            return "" unless stem

            source = [stem.asciimath, stem.latexmath]
              .filter_map { |notation| notation&.value }.first
            source || mathml_text(stem.math)
          end

          def mathml_text(math)
            math&.to_xml.to_s.gsub(/<[^>]+>/, "").split.join
          end
        end

        class SourcecodeRenderer
          include Base
          def render(node)
            node.body&.decoded_content.to_s.each_line(chomp: true) do |line|
              doc << build_paragraph(line, style: body_style_id)
            end
          end
        end

        class QuoteRenderer
          include Base
          def render(node)
            Array(node.paragraphs).each do |p|
              text = Array(p.text).join
              para = build_paragraph(text, style: body_style_id)
              doc << para
            end
          end
        end

        # One paragraph per definition: its terms, then its first paragraph.
        # Anything else in the definition follows as blocks of its own.
        class DefinitionListRenderer
          include Base
          def render(node)
            terms = []
            node.each_mixed_content do |child|
              case child
              when Metanorma::Document::Components::Lists::DtElement
                terms << child
              when Metanorma::Document::Components::Lists::DdElement
                render_entry(terms, child)
                terms = []
              end
            end
            render_entry(terms, nil) unless terms.empty?
          end

          private

          def render_entry(terms, definition)
            first = Array(definition&.p).first
            para = Uniword::Builder::ParagraphBuilder.new
            para.style = body_style_id
            render_terms(terms, para)
            para << build_run(": ")
            inline_renderer.render(first, para)
            doc << para
            render_rest(definition, first) if definition
          end

          def render_terms(terms, para)
            terms.each_with_index do |term, idx|
              para << build_run(", ") unless idx.zero?
              inline_renderer.render(term, para)
            end
          end

          def render_rest(definition, first)
            registry = Registry.new(doc: doc, resolver: resolver)
            definition.each_mixed_content do |child|
              registry.render(child) unless child.equal?(first)
            end
          end

          def inline_renderer = InlineRenderer.new(resolver)
        end

        class PageBreakRenderer
          include Base
          def render(_node)
            doc.page_break
          end
        end

        class HorizontalRuleRenderer
          include Base
          def render(_node)
            para = build_paragraph("---", style: "a")
            doc << para
          end
        end
      end
    end
  end
end
