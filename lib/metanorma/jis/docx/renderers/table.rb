# frozen_string_literal: true

module Metanorma
  module Jis
    module Docx
      module Renderers
        # Renders a TableBlock as a full OOXML <w:tbl> via Uniword's
        # TableBuilder. Uses the template's table styles for header cells
        # and body cells.
        class TableRenderer
          include Base

          def render(node)
            table = Uniword::Builder::TableBuilder.new
            table.width 5000, rule: "pct"
            thead_rows(node).each { |row| render_header_row(table, row) }
            tbody_rows(node).each { |row| render_row(table, row) }
            doc << table
          end

          private

          # Presentation XML puts units in a full-width header row. Word
          # places them in a paragraph above the grid.
          def render_header_row(table, row)
            cell = row.td&.first
            units = cell && cells(row).size == 1 ? units_notes(cell) : []
            return render_row(table, row, header: true) if units.empty?

            units.each { |note| render_unit(note) }
          end

          def render_row(table, row, header: false)
            table.row do |row_builder|
              cells(row).each do |cell|
                row_builder.cell do |cell_builder|
                  render_cell_paragraph(cell, cell_builder, header: header)
                end
              end
            end
          end

          def render_cell_paragraph(cell, cell_builder, header:)
            style = header ? :table_header : :table_body
            if cell.respond_to?(:p) && !Array(cell.p).empty?
              cell.p.each { |block| cell_builder << paragraph(block, style) }
            else
              cell_builder << paragraph(cell, style)
            end
          end

          def thead_rows(node) = Array(node.thead&.tr)
          def tbody_rows(node) = Array(node.tbody&.tr)
          def cells(row) = Array(row.td) + Array(row.th)
        end
      end
    end
  end
end
