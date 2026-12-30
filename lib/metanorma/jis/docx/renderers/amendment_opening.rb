# frozen_string_literal: true

module Metanorma
  module Jis
    module Docx
      module Renderers
        # Fixed paragraphs from JDT2026 定型文/追補_NEW_本文.txt.
        class AmendmentOpeningRenderer
          include Base

          def render(cover)
            heading = "追補#{cover.amendment_number}の序文"
            statement = "#{cover.parent_docidentifier}を，次のように改正する。"
            paragraph(:amendment_preamble, heading)
            paragraph(:amendment_text, statement)
            paragraph(:ruled_paragraph)
            paragraph(:amendment_text, "（以下，改正内容）")
          end

          private

          def paragraph(style, text = nil)
            doc.paragraph(text) do |paragraph|
              paragraph.style = resolver.paragraph_style(style)
            end
          end
        end
      end
    end
  end
end
