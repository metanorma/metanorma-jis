# frozen_string_literal: true

module Metanorma
  module Jis
    module Docx
      module Renderers
        class IndexRenderer
          include Base

          def render(node)
            doc << paragraph("索引", :index_heading)
            render_group(node.kana_index, "用語索引（五十音順）", :index_kana_term)
            render_group(node.latin_index, "用語索引（アルファベット順）", :index_latin_term)
          end

          private

          def render_group(entries, heading, style)
            return if Array(entries).empty?

            doc << paragraph(heading, :index_heading)
            entries.each { |term| doc << paragraph(term, style) }
          end
        end
      end
    end
  end
end
