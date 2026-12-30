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
            style = resolver.lookup(:admonition) || body_style_id
            para = build_paragraph("#{label}#{text_of(node)}", style: style)
            doc << para
          end
          def text_of(node)
            Array(node.paragraphs).map { |p| Array(p.text).join }.join
          end
        end

        class FigureRenderer
          include Base

          def render(node)
            render_title(node.fmt_name) if node.fmt_name
            render_image(node.image) if node.image
            Array(node.figure).each { |subfigure| render(subfigure) }
          end

          private

          def render_title(name)
            style = resolver.lookup(:figure_title) || body_style_id
            doc << build_paragraph(Array(name.text).join, style: style)
          end

          def render_image(image)
            label = image_label(image)
            text = label ? "[image: #{label}]" : "[image]"
            doc << build_paragraph(text, style: body_style_id)
          end

          def image_label(image)
            # Inline data URIs contain the image bytes, not a readable path.
            source = image.source unless image.source.to_s.match?(/\Adata:/i)
            [source, image.filename, image.alt].find { |s| !s.to_s.empty? }
          end
        end

        class FormulaRenderer
          include Base
          def render(node)
            para = Uniword::Builder::ParagraphBuilder.new
            para.style = body_style_id
            stem = node.fmt_stem || node.stem
            InlineRenderer.new(resolver).render(stem, para)
            doc << para
          end
        end

        class SourcecodeRenderer
          include Base
          def render(node)
            style = resolver.lookup(:sourcecode) || body_style_id
            node.body&.decoded_content.to_s.each_line(chomp: true) do |line|
              doc << build_paragraph(line, style: style)
            end
          end
        end

        class QuoteRenderer
          include Base
          def render(node)
            style = resolver.lookup(:quote) || body_style_id
            Array(node.paragraphs).each do |p|
              text = Array(p.text).join
              para = build_paragraph(text, style: style)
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
            children = definition&.each_mixed_content.to_a
            first = children.shift if paragraph?(children.first)
            paragraph_renderer.render(first) do |para|
              render_terms(terms, para)
              para << build_run(": ") if first
            end
            children.each { |child| child_registry.render(child) }
          end

          def render_terms(terms, para)
            terms.each_with_index do |term, idx|
              para << build_run(", ") unless idx.zero?
              inline_renderer.render(term, para)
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
