# frozen_string_literal: true

require "uniword"
require "metanorma/document"

module Metanorma
  module Jis
    module Docx
      # Walk inline content in document order, carrying enclosing formatting
      # down to each text run, including text inside presentation wrappers.
      class InlineRenderer
        Inline = Metanorma::Document::Components::Inline
        TextElements = Metanorma::Document::Components::TextElements
        FORMATS = {
          Inline::EmRawElement => :italic,
          Inline::StrongRawElement => :bold,
          Inline::SubElement => :subscript,
          Inline::SupElement => :superscript,
          Inline::LinkElement => :hyperlink,
          Inline::TtElement => :inline_code,
        }.freeze

        attr_reader :resolver

        def initialize(resolver)
          @resolver = resolver
        end

        def render(node, para, formats = [])
          return unless node

          case node
          when String then add_text_run(para, node, formats)
          when Array
            node.each { |child| render(child, para, formats) }
          else
            render_element(node, para, formats)
          end
        end

        private

        def render_element(node, para, formats)
          format = FORMATS[node.class]
          formats = formats + [format] if format
          if node.ordered? && node.element_order
            node.each_mixed_content { |child| render(child, para, formats) }
          else
            render(plain_content(node), para, formats)
          end
        end

        def plain_content(node)
          case node
          when Inline::StemInlineElement
            stem_content(node)
          when TextElements::Asciiml, TextElements::LatexmathElement
            node.value
          else
            return node.text if node.respond_to?(:text)

            node.content if node.respond_to?(:content)
          end
        end

        # Inline stems are unordered. Prefer the displayed math over
        # alternate source encodings of the same expression.
        def stem_content(node)
          [node.math, node.asciimath, node.latexmath, node.text]
            .find { |values| !Array(values).empty? }
        end

        def add_text_run(para, text, formats)
          return if text.empty?

          run = Uniword::Builder::RunBuilder.new
          run.text(text)
          formats.each { |format| apply_format(run, format) }
          para << run
        end

        def apply_format(run, format)
          case format
          when :hyperlink, :inline_code
            style = resolver.lookup(format)
            run.character_style(style) if style
          else
            run.public_send(format)
          end
        end
      end
    end
  end
end
