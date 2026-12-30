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
        Inline = Metanorma::Document::Components::Inline

        attr_reader :resolver

        def initialize(resolver)
          @resolver = resolver
        end

        def render(paragraph_block, para)
          return unless paragraph_block
          if paragraph_block.mixed_content?
            render_mixed(paragraph_block, para)
          else
            render_plain(paragraph_block, para)
          end
        end

        private

        def render_mixed(node, para)
          display_children(node).each do |value|
            case value
            when String then add_text_run(para, value)
            when Metanorma::Document::Components::IdElements::Bookmark
              add_bookmark(para, value)
            when Metanorma::Document::Components::Inline::EmRawElement
              add_formatted_run(para, value, :italic)
            when Metanorma::Document::Components::Inline::StrongRawElement
              add_formatted_run(para, value, :bold)
            when Metanorma::Document::Components::Inline::SubElement
              add_formatted_run(para, value, :subscript)
            when Metanorma::Document::Components::Inline::SupElement
              add_formatted_run(para, value, :superscript)
            when Metanorma::Document::Components::Inline::LinkElement
              add_link_run(para, value)
            when Metanorma::Document::Components::Inline::TtElement
              add_formatted_run(para, value, :character_style, resolver.lookup(:inline_code))
            when Inline::SemxElement, Inline::SpanElement,
                 Inline::FmtXrefElement, Inline::FmtErefElement,
                 Inline::FmtStemElement
              render_mixed(value, para)
            when nil then next
            else
              add_text_run(para, extract_text(value))
            end
          end
        end

        def add_bookmark(para, bookmark)
          name = bookmark.id || bookmark.anchor
          return if name.to_s.empty?

          id = para.allocator.alloc_bookmark_id
          para << Uniword::Wordprocessingml::BookmarkStart.new(
            id: id, name: name,
          )
          para << Uniword::Wordprocessingml::BookmarkEnd.new(id: id)
        end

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

        def math_text(math)
          Moxml.parse(math.to_xml).xpath("//text()").map(&:text)
            .reject { |text| text.strip.empty? }.join
        end

        def render_plain(node, para)
          text = node.text
          add_text_run(para, text) if text && !text.empty?
        end

        def add_text_run(para, text)
          return if text.nil? || text.to_s.empty?

          # ParagraphBuilder treats newlines in a bare string as Word breaks.
          append_run(para, Uniword::Builder::RunBuilder.new.text(text))
        end

        def add_formatted_run(para, element, format, style_id = nil)
          run = Uniword::Builder::RunBuilder.new
          text = extract_text(element)
          run.text(text)
          case format
          when :bold then run.bold
          when :italic then run.italic
          when :subscript then run.subscript
          when :superscript then run.superscript
          when :underline then run.underline
          when :strike then run.strike
          when :character_style then run.character_style(style_id) if style_id
          end
          append_run(para, run)
        end

        def add_link_run(para, element)
          run = Uniword::Builder::RunBuilder.new
          text = extract_text(element)
          run.text(text)
          link_style = resolver.lookup(:hyperlink)
          run.character_style(link_style) if link_style
          append_run(para, run)
        end

        def append_run(para, run)
          order = para.model.element_order
          return para << run unless order&.last&.name == "bookmarkEnd"

          # Uniword merges matching runs even across a bookmark. Record the
          # first run after it separately so the bookmark stays in place.
          return if run.model.text_string.empty?

          para.model.runs << run.build
          order << Lutaml::Xml::Element.new("Element", "r")
        end

        def extract_text(element)
          return element if element.is_a?(String)
          return "" if element.nil?
          return math_text(element) if element.is_a?(Inline::MathElement)
          return direct_text(element) unless element.mixed_content?

          display_children(element).map { |child| extract_text(child) }.join
        end

        def direct_text(element)
          attributes = element.class.attributes
          return Array(element.text).join if attributes.key?(:text)
          return Array(element.content).join if attributes.key?(:content)

          ""
        end
      end
    end
  end
end
