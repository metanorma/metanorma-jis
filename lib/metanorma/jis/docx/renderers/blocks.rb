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

          Lists = Metanorma::Document::Components::Lists
          Note = Metanorma::Document::Components::Blocks::NoteBlock
          Paragraph = Metanorma::Document::Components::Paragraphs::ParagraphBlock
          Table = Metanorma::Document::Components::Tables::TableBlock
          Sourcecode = Metanorma::Document::Components::AncillaryBlocks::SourcecodeBlock
          BLOCKS = [Paragraph, Lists::List, Note, Table, Sourcecode].freeze

          def render(node)
            doc << paragraph(node.fmt_name, :definition) if node.fmt_name
            table = Uniword::Builder::TableBuilder.new
            table.model.properties.table_borders = borderless
            each_entry(node) do |term, definition|
              table.row do |row|
                row.cell { |cell| cell << paragraph(term, :definition_term) }
                row.cell { |cell| render_content(cell, definition) }
              end
            end
            doc << table
            render_notes(doc, node)
          end

          private

          def each_entry(node, &)
            Array(node.dt).zip(Array(node.dd), &)
          end

          def borderless
            none = Uniword::Wordprocessingml::Border.new(val: "nil")
            Uniword::Wordprocessingml::TableBorders.new(
              top: none, bottom: none, left: none, right: none,
              inside_h: none, inside_v: none
            )
          end

          def render_content(cell, node, marker = nil)
            children = content_children(node)
            children = [nil] if children.empty?

            groups = children.slice_when { |a, b| block?(a) || block?(b) }
            groups.each do |group|
              render_group(cell, group, marker)
              marker = nil
            end
          end

          def content_children(node)
            return [] unless node
            return content_in_order(node) if node.element_order
            return Array(node.paragraphs) if node.is_a?(Lists::ListItem)

            Array(node.p)
          end

          def content_in_order(node)
            children = node.each_mixed_content.to_a
            return children unless node.is_a?(Lists::ListItem)

            children.reject do |child|
              child.equal?(node.fmt_name) ||
                (child.is_a?(String) && child.strip.empty?)
            end
          end

          def block?(node)
            BLOCKS.any? { |type| node.is_a?(type) }
          end

          def render_group(cell, group, marker)
            case node = group.first
            when Note then render_note(cell, node)
            when Lists::DefinitionList then render_nested_list(cell, node)
            when Lists::UnorderedList then render_items(cell, node)
            when Table then render_table(cell, node)
            when Sourcecode then render_sourcecode(cell, node)
            else cell << paragraph([marker, *group], :definition_body)
            end
          end

          def render_items(cell, list)
            ordered = list.is_a?(Lists::OrderedList)
            start = (list.start || 1).to_i if ordered
            list.listitem.each_with_index do |item, index|
              marker = ordered ? "#{start + index}. " : "・ "
              marker = [item.fmt_name, " "] if item.fmt_name
              render_content(cell, item, marker)
            end
            render_notes(cell, list)
          end

          def render_table(cell, table)
            [table.thead, table.tbody, table.tfoot].compact.each do |section|
              section.tr.each do |row|
                row.each_mixed_content do |entry|
                  cell << paragraph(entry, :definition_body)
                end
              end
            end
          end

          def render_sourcecode(cell, node)
            text = node.body&.decoded_content || node.content
            cell << paragraph(text, :definition_body)
          end

          def render_nested_list(cell, list)
            cell << paragraph(list.fmt_name, :definition) if list.fmt_name
            each_entry(list) do |term, definition|
              cell << paragraph(term, :definition_term)
              render_content(cell, definition)
            end
            render_notes(cell, list)
          end

          def render_notes(target, list)
            Array(list.note).each { |note| render_note(target, note) }
          end

          def render_note(target, note)
            target << paragraph(note.fmt_name, :note) if note.fmt_name
            Array(note.content).each { |p| target << paragraph(p, :note) }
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
