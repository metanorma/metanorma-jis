# frozen_string_literal: true

require "uniword"

module Metanorma
  module Jis
    module Docx
      # The JDT2019 layout includes all four faces and their section breaks.
      # Bind the named paragraph slots to the destination document's styles.
      class CoverRenderer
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
          render_layout(doc, layout.elements, boilerplate, cover)
        end

        private

        def render_layout(doc, blocks, boilerplate, cover)
          return blocks.each { |block| doc << block } unless boilerplate

          registry = Renderers::Registry.new(doc: doc, resolver: resolver,
                                             language: cover.language)
          notices = Renderers::CoverNoticesRenderer.new(
            doc: doc, resolver: resolver, registry: registry, context: cover,
          )
          notices.render(boilerplate, blocks)
        end

        def fill_fields(layout, fields, allocator)
          paragraphs(layout).each do |paragraph|
            fill_paragraph(paragraph, fields, allocator)
          end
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
