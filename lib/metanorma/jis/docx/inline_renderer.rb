# frozen_string_literal: true

require "uniword"
require "metanorma/document"
require "moxml"

module Metanorma
  module Jis
    module Docx
      # Renders inline model elements to Uniword RunBuilder objects.
      # Walks ParagraphBlock#each_mixed_content in document order and
      # emits one RunBuilder per inline element with appropriate
      # formatting (bold, italic, subscript, etc.).
      #
      # Pure transformation: model node + ParagraphBuilder → populated
      # ParagraphBuilder. No state, no side effects beyond mutating the
      # passed paragraph builder.
      class InlineRenderer
        attr_reader :resolver

        def initialize(resolver)
          @resolver = resolver
        end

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

        def render(node, para, formats = [])
          return unless node

          if node.is_a?(String)
            add_text_run(para, node, formats)
          elsif node.mixed_content?
            format = FORMATS[node.class]
            formats += [format] if format
            display_children(node).each { |child| render(child, para, formats) }
          else
            add_text_run(para, plain_text(node), formats)
          end
        end

        private

        # Presentation XML keeps the source alongside its displayed copy.
        # Match by id so unrelated links and references keep their labels.
        def display_children(node)
          children = node.each_mixed_content.to_a
          sources = children.grep(Inline::SemxElement)
          children.grep(Inline::FmtStemElement).each do |stem|
            sources.concat(Array(stem.semx))
          end
          ids = sources.filter_map(&:source)
          children.reject do |child|
            mirrored?(child, ids) || alternate_math?(node, child)
          end
        end

        def mirrored?(child, ids)
          !ids.empty? && child.respond_to?(:id) && ids.include?(child.id)
        end

        # A rendered stem can include the source notation as well as
        # localized text or MathML. Only the displayed form belongs in Word.
        def alternate_math?(node, child)
          child.is_a?(Inline::AsciimathElement) &&
            node.is_a?(Inline::SemxElement) &&
            (Array(node.math).any? || !Array(node.text).join.strip.empty?)
        end

        def plain_text(node)
          case node
          when Inline::StemInlineElement
            inline_stem(node) || Array(node.text).join
          when TextElements::StemElement then block_stem(node)
          when Inline::MathElement then math_text(node)
          else direct_text(node)
          end
        end

        def direct_text(node)
          attributes = node.class.attributes
          return Array(node.text).join if attributes.key?(:text)

          Array(node.content).grep(String).join if attributes.key?(:content)
        end

        def inline_stem(node)
          Array(node.asciimath).first&.text ||
            Array(node.latexmath).first&.value ||
            math_text(Array(node.math).first)
        end

        def block_stem(node)
          node.asciimath&.value || node.latexmath&.value ||
            math_text(node.math)
        end

        def math_text(math)
          return unless math

          Moxml.parse(math.to_xml).xpath("//text()").map(&:text)
            .reject { |text| text.strip.empty? }.join
        end

        def add_text_run(para, text, formats)
          return if text.nil? || text.empty?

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
