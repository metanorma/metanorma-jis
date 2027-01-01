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
            units_notes(node).each { |note| render_unit(note) }
            doc << paragraph(node.fmt_name, :figure_title) if node.fmt_name
            render_image(node.image) if node.image
            DefinitionListRenderer
              .new(doc: doc, resolver: resolver, registry: @registry)
              .render_attached(node)
          end

          private

          def render_image(image)
            doc << paragraph("[image: #{image.source}]", :figure)
          end
        end

        class FormulaRenderer
          include Base

          def render(node)
            doc << paragraph(self.class.content(node), :formula)
            DefinitionListRenderer
              .new(doc: doc, resolver: resolver, registry: @registry)
              .render_attached(node)
          end

          def self.content(node)
            number = [" ", node.fmt_name] if node.fmt_name
            [node.fmt_stem || node.stem || node, number]
          end
        end

        class SourcecodeRenderer
          include Base

          def render(node)
            style = resolver.paragraph_style(:sourcecode)
            self.class.each_line(node) do |line|
              doc << build_paragraph(line, style: style)
            end
          end

          def self.each_line(node, &)
            code = node.body&.decoded_content || Array(node.content).join
            code.each_line(chomp: true, &)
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

          Components = Metanorma::Document::Components
          Blocks = Components::Blocks
          Ancillary = Components::AncillaryBlocks
          Lists = Components::Lists
          Inline = Components::Inline

          def render(node, target: doc)
            target << paragraph(node.fmt_name, :definition) if node.fmt_name
            target << build_table(Array(node.dt).zip(Array(node.dd)))
            render_notes(target, node)
          end

          # A formula has one dl, a figure can have several, and both
          # can carry a symbol list inside a key.
          def render_attached(node, target: doc)
            [node, node.key].compact.each do |source|
              render_symbol_paragraphs(target, source.p)
              Array(source.dl).each { |list| render(list, target: target) }
            end
          end

          private

          # JIS presentation XML flattens figure lists into p[@class="dl"].
          # ISO's single-symbol formula becomes a complete "where" sentence.
          def render_symbol_paragraphs(target, paragraphs)
            paragraphs.chunk { |p| p.class_attr == "dl" }.each do |list, group|
              if list
                target << build_table(group.map { |p| symbol_pair(p) })
              else
                group.each { |p| target << paragraph(p, symbol_style(p)) }
              end
            end
          end

          def symbol_style(para)
            para.class_attr == "ListTitle" ? :definition : :definition_body
          end

          # Split only the delimiter inserted by PresentationList, leaving
          # inline nodes on both sides for InlineRenderer.
          def symbol_pair(para)
            parts = para.each_mixed_content.to_a
            index = parts.index do |part|
              part.is_a?(String) && part.include?(": ")
            end
            return [parts, []] unless index

            term, _, body = parts[index].partition(": ")
            [parts.take(index) + [term], [body] + parts.drop(index + 1)]
          end

          def build_table(entries)
            table = Uniword::Builder::TableBuilder.new
            table.model.properties.table_borders = borderless
            entries.each { |term, body| add_row(table, term, body) }
            table.build
          end

          def add_row(table, term, definition)
            table.row do |row|
              row.cell { |cell| cell << paragraph(term, :definition_term) }
              row.cell { |cell| render_definition(cell, definition) }
            end
          end

          def render_definition(cell, definition)
            render_content(cell, definition)
            # Even an empty listing or a nested table must end in a paragraph.
            return if cell.model.element_order&.last&.name == "p"

            cell << paragraph(nil, :definition_body)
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
            return node if node.is_a?(Array)
            return content_in_order(node) if node.element_order
            return Array(node.paragraphs) if node.respond_to?(:paragraphs)

            Array(node.p)
          end

          def content_in_order(node)
            # Captions and item markers are placed explicitly. Reference
            # labels are alternatives for citations elsewhere in the text.
            node.each_mixed_content.reject do |child|
              child.is_a?(Inline::FmtNameElement) ||
                child.is_a?(Inline::NameWithIdElement) ||
                child.is_a?(Inline::FmtXrefLabelElement) ||
                (child.is_a?(String) && child.strip.empty?)
            end
          end

          def block?(node)
            node.is_a?(Blocks::BasicBlock) || node.is_a?(Blocks::BasicBlockNoNotes)
          end

          def render_group(cell, group, marker)
            case node = group.first
            when Blocks::NoteBlock then render_note(cell, node)
            when Lists::DefinitionList then render(node, target: cell)
            when Lists::UnorderedList then render_items(cell, node)
            when Components::Tables::TableBlock then render_table(cell, node)
            when Ancillary::SourcecodeBlock then render_sourcecode(cell, node)
            else render_text_group(cell, group, marker)
            end
          end

          def render_text_group(cell, group, marker)
            case node = group.first
            when Ancillary::FormulaBlock then render_formula(cell, node, marker)
            when Ancillary::FigureBlock then render_figure(cell, node)
            when Ancillary::ExampleBlock
              marker = [marker, node.fmt_name, " "] if node.fmt_name
              render_content(cell, node, marker)
            when Components::MultiParagraph::QuoteBlock
              render_content(cell, node, marker)
            else cell << paragraph([marker, *group], :definition_body)
            end
          end

          def render_figure(cell, node)
            FigureRenderer
              .new(doc: cell, resolver: resolver, registry: registry)
              .render(node)
            # FigureRenderer has already printed the units above the figure.
            (Array(node.note) - units_notes(node))
              .each { |note| render_note(cell, note) }
          end

          def render_formula(cell, node, marker)
            content = [marker, FormulaRenderer.content(node)]
            cell << paragraph(content, :definition_body)
            render_attached(node, target: cell)
            render_notes(cell, node)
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
            caption = table.fmt_name
            cell << paragraph(caption, :definition_body) if caption
            [table.thead, table.tbody, table.tfoot].compact.each do |section|
              section.tr.each do |row|
                row.each_mixed_content do |entry|
                  cell << paragraph(entry, :definition_body)
                end
              end
            end
            render_notes(cell, table)
          end

          def render_sourcecode(cell, node)
            SourcecodeRenderer.each_line(node) do |line|
              cell << paragraph(line, :definition_body)
            end
          end

          def render_notes(target, list)
            Array(list.note).each { |note| render_note(target, note) }
          end

          def render_note(target, note)
            target << paragraph(note.fmt_name, :note) if note.fmt_name
            Array(note.content).each { |p| target << paragraph(p, :note) }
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
