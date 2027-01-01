# frozen_string_literal: true

module Metanorma
  module Jis
    module Docx
      module Renderers
        # Insert the presentation statements in the JDT cover's notice area.
        class CoverNoticesRenderer < ClauseRenderer
          Paragraph = Metanorma::Document::Components::Paragraphs::ParagraphBlock
          Inline = Metanorma::Document::Components::Inline

          # boilerplate-ja.adoc supplies this paragraph for every doctype.
          # The JDT layouts already carry their own closing notice, including
          # different validity periods for technical reports and specifications.
          JIS_REVIEW_NOTICE =
            "なお，日本産業規格は，産業標準化法の規定によって，少なくとも5年を経過する日までに" \
            "日本産業標準調査会の審議に付され，速やかに，確認，改正又は廃止されます。"
          EN_REVIEW_NOTICE =
            "In accordance with the provisions of the Industrial " \
            "Standardization Law, Japanese Industrial Standards shall be " \
            "reviewed by the Japan Industrial Standards Committee by the " \
            "date when at least five years have passed. It will be put up " \
            "for discussion and promptly confirmed, amended or repealed."

          def render(boilerplate, blocks)
            @style = resolver.paragraph_style_by_name("記事欄＿段落")
            fixed = blocks.select { |b| notice_slot?(b) && !b.text.empty? }
            notices = notice_content(boilerplate, fixed)
            blocks.each { |block| render_slot(block, notices, fixed.first) }
          end

          private

          def notice_slot?(block)
            block.is_a?(Uniword::Wordprocessingml::Paragraph) &&
              block.style&.value == @style
          end

          def notice_content(boilerplate, fixed)
            printed = fixed.map { |p| p.text.gsub(/[[:space:]]/, "") }
            printed << JIS_REVIEW_NOTICE
            blocks = boilerplate.cover_statements.flat_map do |statement|
              notice_blocks(statement)
            end
            blocks.reject do |block|
              next unless block.is_a?(Paragraph)

              text = Metanorma::Document::PlainText.call(block)
              printed.include?(text.gsub(/[[:space:]]/, ""))
            end
          end

          def notice_blocks(section)
            child_blocks(section).flat_map do |block|
              if block.is_a?(Model::Sections::JisClauseSection)
                notice_blocks(block)
              elsif section.fmt_title && block.equal?(section.title)
                []
              else
                [block]
              end
            end
          end

          # TR and TS also have blank lines after the closing notice. Keep
          # overflow with the contact details, ahead of the fixed text.
          def render_slot(block, notices, closing)
            if block.equal?(closing)
              notices.each { |notice| render_notice(notice) }
              notices.clear
            elsif notices.any? && notice_slot?(block)
              return render_notice(notices.shift, block)
            end
            doc << block
          end

          def render_notice(node, slot = nil)
            case node
            when Paragraph, Inline::TitleWithAnnotationElement, Inline::FmtTitleElement
              doc << notice_paragraph(node, slot)
            else
              registry.render(node)
            end
          end

          def notice_paragraph(node, slot)
            para = Uniword::Builder::ParagraphBuilder.new(
              slot, allocator: doc.allocator
            )
            para.style = @style
            @inline ||= InlineRenderer.new(resolver)
            @inline.render(notice_inlines(node), para)
            para
          end

          # In boilerplate-en.adoc the review notice shares a paragraph with
          # the contact address. Keep the address and its inline formatting.
          def notice_inlines(node)
            return node unless node.is_a?(Paragraph) && technical_cover?

            parts = node.each_mixed_content.to_a
            return node unless parts.last.is_a?(String)

            last = parts.last.rstrip
            return node unless last.end_with?(EN_REVIEW_NOTICE)

            parts[-1] = last.delete_suffix(EN_REVIEW_NOTICE).rstrip
            parts
          end

          def technical_cover?
            %w[technical-report technical-specification]
              .include?(context.routing_doctype)
          end
        end
      end
    end
  end
end
