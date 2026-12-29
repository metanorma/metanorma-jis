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
            name = node.fmt_name
            if name
              title = build_paragraph(Array(name.text).join,
                                      style: figure_title_style_id)
              doc << title
            end
            (node.image || []).each do |img|
              doc << build_paragraph("[image: #{img.src}]",
                                     style: resolver.lookup(:body_text) || "af")
            end
          end
          def figure_title_style_id = resolver.lookup(:figure_title) || "af"
        end

        class FormulaRenderer
          include Base
          def render(node)
            doc << build_paragraph(Array(node.text).join,
                                   style: resolver.lookup(:body_text) || "af")
          end
        end

        class SourcecodeRenderer
          include Base
          def render(node)
            Array(node.lines).each do |line|
              doc << build_paragraph(line,
                                     style: resolver.lookup(:sourcecode) || "af")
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
            doc << paragraph(node.fmt_name, :definition) if node.fmt_name
            table = Uniword::Builder::TableBuilder.new
            table.model.properties.table_borders = borderless
            Array(node.dt).zip(Array(node.dd)) do |term, definition|
              table.row do |row|
                row.cell { |cell| cell << paragraph(term, :definition_term) }
                row.cell { |cell| render_definition(cell, definition) }
              end
            end
            doc << table
          end

          private

          def borderless
            none = Uniword::Wordprocessingml::Border.new(val: "nil")
            Uniword::Wordprocessingml::TableBorders.new(
              top: none, bottom: none, left: none, right: none,
              inside_h: none, inside_v: none
            )
          end

          def render_definition(cell, definition)
            children = definition_children(definition)
            return cell << paragraph(nil, :definition_body) if children.empty?

            # Each p stands alone. Adjacent inline children share a paragraph.
            type = Metanorma::Document::Components::Paragraphs::ParagraphBlock
            children.slice_when { |a, b| a.is_a?(type) || b.is_a?(type) }
              .each { |group| cell << paragraph(group, :definition_body) }
          end

          def definition_children(definition)
            return Array(definition&.p) unless definition&.element_order

            definition.each_mixed_content.to_a
          end

          def paragraph(node, style)
            para = Uniword::Builder::ParagraphBuilder.new
            para.style = resolver.paragraph_style(style)
            @inline_renderer ||= InlineRenderer.new(resolver)
            @inline_renderer.render(node, para)
            para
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
