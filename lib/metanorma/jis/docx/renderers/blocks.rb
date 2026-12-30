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
            name = node.fmt_name || node.name
            render_title(name) if name
            return unless node.image

            doc << build_paragraph("[image: #{node.image.source}]",
                                   style: resolver.paragraph_style(:figure))
          end

          private

          def render_title(name)
            style = resolver.paragraph_style(:figure_title)
            doc << build_paragraph(Metanorma::Document::PlainText.call(name),
                                   style: style)
          end
        end

        class FormulaRenderer
          include Base

          def render(node)
            stem = node.fmt_stem || node.stem || node
            doc << build_paragraph(Metanorma::Document::PlainText.call(stem),
                                   style: resolver.paragraph_style(:formula))
          end
        end

        class SourcecodeRenderer
          include Base

          def render(node)
            source = node.body&.decoded_content || Array(node.content).join
            style = resolver.paragraph_style(:sourcecode)
            source.each_line(chomp: true) do |line|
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
            style = resolver.paragraph_style(:definition)
            Array(node.dt).zip(Array(node.dd)) do |term, description|
              dt = Metanorma::Document::PlainText.call(term)
              dd = description_text(description)
              doc << build_paragraph("#{dt}: #{dd}", style: style)
            end
          end

          private

          # Blocks are separated by a space, direct inline text is not.
          def description_text(description)
            content = description
            if Array(description&.p).any?
              content = description.each_mixed_content.to_a
            end
            Metanorma::Document::PlainText.call(content)
          end
        end

        class PageBreakRenderer
          include Base

          def render(node)
            registry.section_manager.page_break(node.orientation)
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
