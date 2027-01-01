# frozen_string_literal: true

module Metanorma
  module Jis
    module Docx
      module Renderers
        # JDT_解説 uses the annex clause hierarchy beneath a standard title block.
        class CommentaryRenderer < AnnexRenderer
          TITLE_FIELDS = {
            "CommentaryStandardNumber" => :commentary_number,
            "CommentaryStandardName" => :commentary_title,
            "zzSTDTitle1" => :commentary_title,
          }.freeze

          def render(node, level = 1, cover: nil)
            return super(node, level) unless level == 1

            render_heading(node, cover)
            render_children(node, level)
          end

          private

          def render_heading(node, cover)
            fields = Array(node.paragraphs).group_by { |p| title_field(p) }
            number = standard_number(fields[:commentary_number]&.first, cover)
            render_number(number, cover) if number
            render_titles(fields[:commentary_title], cover)
            doc << paragraph("解　説", :commentary_title)
          end

          def render_titles(titles, cover)
            titles ||= [cover&.title_ja(formatted: true)].compact
            titles.each { |title| doc << paragraph(title, :commentary_title) }
          end

          def render_number(number, cover)
            doc << paragraph(number, :commentary_number)
            identifier = cover&.identical_standard_identifier.to_s.strip
            idt = "（#{format_year(identifier)}）" unless identifier.empty?
            doc << paragraph(idt, :commentary_idt)
          end

          def standard_number(field, cover)
            number = cover&.docidentifier || cover&.docnumber
            number = Metanorma::Document::PlainText.call(field) if field
            return if number.to_s.empty?

            "JIS #{format_year(number).delete_prefix('JIS ')}"
          end

          def format_year(number)
            number.sub(/\s*[:：]\s*(?=\d{4}\z)/, "：")
          end

          # Presentation XML already includes the standard number and name.
          def child_blocks(node)
            super.reject { |block| title_field(block) }
          end

          def title_field(block)
            TITLE_FIELDS[block.class_attr] if block.respond_to?(:class_attr)
          end
        end
      end
    end
  end
end
