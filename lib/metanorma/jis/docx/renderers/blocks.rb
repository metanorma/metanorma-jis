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
          def note_style_id = resolver.lookup(:note) || "af"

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
          def example_style_id = resolver.lookup(:example) || "af"
          def text_of(node)
            Array(node.paragraphs).map { |p| Array(p.text).join }.join
          end
        end

        class AdmonitionRenderer
          include Base
          def render(node)
            label = node.type ? "#{node.type.upcase}　" : ""
            para = build_paragraph("#{label}#{text_of(node)}",
                                   style: admonition_style_id)
            doc << para
          end
          def admonition_style_id = resolver.lookup(:admonition) || "af"
          def text_of(node)
            Array(node.paragraphs).map { |p| Array(p.text).join }.join
          end
        end

        class FigureRenderer
          include Base

          def render(node)
            render_caption(node.fmt_name || node.name)
            return unless node.image

            doc << build_paragraph("[image: #{node.image.source}]",
                                   style: resolver.lookup(:body_text) || "af")
          end

          private

          def render_caption(name)
            return unless name

            style = resolver.lookup(:figure_title) || "af"
            doc << build_paragraph(Metanorma::Document::PlainText.call(name),
                                   style: style)
          end
        end

        class FormulaRenderer
          include Base

          def render(node)
            stem = node.fmt_stem || node.stem
            text = Metanorma::Document::PlainText.call(stem)
            doc << build_paragraph(text,
                                   style: resolver.lookup(:body_text) || "af")
          end
        end

        class SourcecodeRenderer
          include Base

          def render(node)
            code = node.body&.decoded_content || node.content.to_s
            style = resolver.lookup(:sourcecode) || "af"
            code.each_line(chomp: true) do |line|
              doc << build_paragraph(line, style: style)
            end
          end
        end

        class QuoteRenderer
          include Base
          def render(node)
            Array(node.paragraphs).each do |p|
              text = Array(p.text).join
              para = build_paragraph(text, style: quote_style_id)
              doc << para
            end
          end
          def quote_style_id = resolver.lookup(:quote) || "af"
        end

        class DefinitionListRenderer
          include Base

          def render(node)
            style = resolver.lookup(:definition) || "af"
            Array(node.dt).zip(Array(node.dd)).each do |term, definition|
              dt = Metanorma::Document::PlainText.call(term)
              dd = Metanorma::Document::PlainText.call(definition)
              doc << build_paragraph("#{dt}: #{dd}", style: style)
            end
          end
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
