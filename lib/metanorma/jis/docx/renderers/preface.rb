# frozen_string_literal: true

module Metanorma
  module Jis
    module Docx
      module Renderers
        # Render front matter in presentation order, falling back to XML order.
        class PrefaceRenderer < ClauseRenderer
          Paragraph = Metanorma::Document::Components::Paragraphs::ParagraphBlock

          def render(model, blocks: preface_blocks(model.preface))
            if model.boilerplate
              covered = model.cover ? model.boilerplate.cover_statements : []
              render_blocks(model.boilerplate, except: covered)
            end
            render_statement(model.foreword, "まえがき") if model.foreword
            render_preface(model.preface, blocks) if model.preface
          end

          # JDT_追補_国際規格指示無し starts directly with the foreword.
          # Filter before opening a section so a TOC alone leaves no blank page.
          def preface_blocks(preface, contents: true)
            return [] unless preface

            blocks = child_blocks(preface)
            blocks.reject! { |block| contents_clause?(block) } unless contents
            display_order(blocks)
          end

          private

          def display_order(blocks)
            ordered = blocks.all? do |block|
              block.is_a?(Lutaml::Model::Serializable) &&
                block.class.attributes.key?(:displayorder) && block.displayorder
            end

            ordered ? blocks.sort_by(&:displayorder) : blocks
          end

          def contents_clause?(block)
            block.respond_to?(:type) && block.type == "toc"
          end

          def render_preface(preface, blocks)
            blocks.each do |block|
              if block.equal?(preface.foreword)
                render_statement(block, "まえがき")
              elsif block.equal?(preface.introduction)
                registry.render(block)
              else
                render_block(block, :foreword_text)
              end
            end
          end

          def render_contents(section)
            title = section.fmt_title || section.title || "目　次"
            doc << paragraph(title, :toc_heading)
            doc << paragraph("ページ", :toc_page)
            render_blocks(section, :toc1)
          end

          def render_statement(section, fallback = nil)
            return render_contents(section) if section.type == "toc"

            title = section.fmt_title || section.title || fallback
            doc << paragraph(title, :foreword) if title
            render_blocks(section)
          end

          def render_blocks(section, style = :foreword_text, except: [])
            (child_blocks(section) - except).each do |block|
              render_block(block, style)
            end
          end

          def render_block(block, style)
            # Quotes and admonitions inherit from ParagraphBlock but their
            # renderers supply their own styles.
            if block.instance_of?(Paragraph)
              registry.render(block, default_style: style)
            elsif block.is_a?(Model::Sections::JisClauseSection)
              render_statement(block)
            else
              registry.render(block)
            end
          end
        end
      end
    end
  end
end
