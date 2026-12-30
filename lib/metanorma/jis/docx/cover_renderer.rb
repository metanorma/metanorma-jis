# frozen_string_literal: true

require "uniword"

module Metanorma
  module Jis
    module Docx
      # The JDT2019 layout includes all four faces and their section breaks.
      # Bind the named paragraph slots to the destination document's styles.
      class CoverRenderer
        NOTICE_STYLE = "記事欄＿段落"

        attr_reader :resolver

        def initialize(resolver)
          @resolver = resolver
          @inline = InlineRenderer.new(resolver)
        end

        def render(cover, doc, route = nil, boilerplate: nil)
          return unless cover

          route ||= TemplateRouter.route(cover)
          render_heading(doc, route.cover_title)
          layout = load_layout(route.cover_layout)
          fill_fields(layout, cover_fields(cover), doc.allocator)
          blocks = layout.elements
          fill_notices(blocks, boilerplate, doc.allocator) if boilerplate
          blocks.each { |block| doc << block }
        end

        private

        def fill_fields(layout, fields, allocator)
          paragraphs(layout).each do |paragraph|
            fill_paragraph(paragraph, fields, allocator)
          end
        end

        def notice_slots(blocks)
          style = resolver.paragraph_style_by_name(NOTICE_STYLE)
          slots = blocks.grep(Uniword::Wordprocessingml::Paragraph)
            .select { |p| p.style&.value == style }
          slots.partition { |p| p.text.empty? }
        end

        def fill_notices(blocks, boilerplate, allocator)
          blanks, fixed = notice_slots(blocks)
          lines = notice_fields(boilerplate, fixed)
          expand_slots(blocks, blanks, lines.size) if lines.size > blanks.size
          lines.each_with_index do |line, index|
            slot = blanks[index]
            builder = Uniword::Builder::ParagraphBuilder.new(
              slot, allocator: allocator
            )
            @inline.render(line, builder)
          end
        end

        # The closing notice is already printed in the JDT layout. The
        # presentation converter can add spaces around numbers and in words.
        def notice_fields(boilerplate, fixed)
          printed = fixed.map { |p| p.text.gsub(/[[:space:]]/, "") }
          lines = boilerplate.cover_statements.flat_map { |s| notice_lines(s) }
          lines.reject do |line|
            text = Metanorma::Document::PlainText.call(line)
            printed.include?(text.gsub(/[[:space:]]/, ""))
          end
        end

        def notice_lines(section)
          Array(section.paragraphs) +
            Array(section.clause).flat_map { |child| notice_lines(child) }
        end

        def expand_slots(blocks, blanks, count)
          last = blanks.last
          extra = Array.new(count - blanks.size) do
            builder = Uniword::Builder::ParagraphBuilder.new
            builder.style = last.style.value
            builder.model
          end
          blocks.insert(blocks.index { |p| p.equal?(last) } + 1, *extra)
          blanks.concat(extra)
        end

        def load_layout(path)
          xml = File.read(path, encoding: "UTF-8")
          Uniword::Wordprocessingml::Body.from_xml(xml)
        end

        def render_heading(doc, title)
          doc.paragraph(title) do |paragraph|
            # JDT names the heading style after the former label.
            paragraph.style = resolver.paragraph_style_by_name("日本工業規格")
          end
        end

        def paragraphs(layout)
          cells = layout.tables.flat_map(&:rows).flat_map(&:cells)
          layout.paragraphs + cells.flat_map(&:paragraphs)
        end

        def fill_paragraph(paragraph, fields, allocator)
          name = paragraph.style&.value
          return unless name

          # Lutaml freezes parsed element order. The builder appends a run.
          paragraph.element_order = paragraph.element_order.dup
          builder = Uniword::Builder::ParagraphBuilder.new(paragraph,
                                                           allocator: allocator)
          builder.style = resolver.paragraph_style_by_name(name)
          fill_value(builder, fields[name])
        end

        def fill_value(builder, value)
          if value.is_a?(Model::Cover::Title)
            @inline.render(value, builder)
          elsif value
            builder << value
          end
        end

        def cover_fields(cover)
          japanese = cover.title_ja(formatted: true)
          identifiers(cover).merge(
            "表紙１＿規格名称" => japanese,
            "表紙１＿追補番号" => "追補#{cover.amendment_number}",
            "原案作成用段落１" => cover.ext&.drafter || cover.ext&.proposer,
            "表紙３＿規格名称" => japanese,
            "表紙４＿規格名称（英語）" => cover.title_en(formatted: true),
            "表紙４＿追補番号" => "AMENDMENT #{cover.amendment_number}".strip,
          )
        end

        def identifiers(cover)
          number = cover.docidentifier || cover.docnumber
          degree = cover.intl_alignment
          marker = "(#{degree.upcase})" if %i[idt mod neq].include?(degree)
          fields = { "表紙３＿規格番号" => number }
          %w[表紙１ 表紙４].each do |face|
            fields["#{face}＿規格番号"] = number
            fields["#{face}＿IDT番号"] = marker
            fields["#{face}＿団体略称"] = cover.committee
          end
          fields
        end
      end
    end
  end
end
