# frozen_string_literal: true

module Metanorma
  module Jis
    module Docx
      module Renderers
        # Render front matter in presentation order, falling back to XML order.
        class PrefaceRenderer < ClauseRenderer
          def render(model)
            if model.boilerplate
              covered = model.cover ? model.boilerplate.cover_statements : []
              render_blocks(model.boilerplate, except: covered)
            end
            render_statement(model.foreword, "まえがき") if model.foreword
            render_preface(model.preface) if model.preface
          end

          private

          def preface_sections(preface)
            sections = child_blocks(preface)
            return sections unless sections.all?(&:displayorder)

            sections.sort_by(&:displayorder)
          end

          def render_preface(preface)
            preface_sections(preface).each do |section|
              if section.type == "toc"
                render_contents(section)
              elsif section.equal?(preface.introduction)
                registry.render(section)
              else
                fallback = "まえがき" if section.equal?(preface.foreword)
                render_statement(section, fallback)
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
            title = section.fmt_title || section.title || fallback
            doc << paragraph(title, :foreword) if title
            render_blocks(section)
          end

          def render_blocks(section, style = :foreword_text, except: [])
            (child_blocks(section) - except).each do |block|
              case block
              when Metanorma::Document::Components::Paragraphs::ParagraphBlock
                doc << paragraph(block, style)
              when Model::Sections::JisClauseSection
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
end
