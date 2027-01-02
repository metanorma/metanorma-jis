# frozen_string_literal: true

require "uniword"
require "metanorma/document"
require "moxml"

module Metanorma
  module Jis
    module Docx
      # Walk inline content in document order, carrying enclosing formatting
      # down to each text run, including text inside presentation wrappers.
      class InlineRenderer
        Inline = Metanorma::Document::Components::Inline
        Wml = Uniword::Wordprocessingml
        TextElements = Metanorma::Document::Components::TextElements
        FORMATS = {
          Inline::EmRawElement => :italic,
          Inline::StrongRawElement => :emphasis,
          Inline::SubElement => :subscript,
          Inline::SupElement => :superscript,
          Inline::LinkElement => :hyperlink,
          Inline::TtElement => :inline_code,
        }.freeze
        SEMX_SOURCES = {
          Inline::XrefElement => "xref",
          Inline::ErefElement => "eref",
          Inline::LinkElement => "link",
          Inline::ConceptElement => "concept",
          Inline::StemInlineElement => "stem",
          TextElements::StemElement => "stem",
        }.freeze

        attr_reader :resolver

        def initialize(resolver, footnotes: nil)
          @resolver = resolver
          @footnotes = Array(footnotes&.fmt_fn_body).to_h { |fn| [fn.id, fn] }
        end

        def render(node, para, formats = [])
          return unless node

          case node
          when String then add_text_run(para, node, formats)
          when Array then render_children(node, para, formats)
          when Inline::TabElement then para << tab_run
          when Metanorma::Document::Components::IdElements::Bookmark
            add_bookmark(para, node)
          when Inline::FnElement then footnote_bookmarks(para, node)
          else render_element(node, para, formats)
          end
        end

        private

        def tab_run
          Uniword::Wordprocessingml::Run.new(
            tab: Uniword::Wordprocessingml::Tab.new,
          )
        end

        # Presentation XML assigns index targets to the formatted footnote
        # body. Anchor them at the callout in the main Word document.
        def footnote_bookmarks(para, node)
          body = @footnotes.delete(node.target)
          paragraphs = body&.semx&.p || node.p
          paragraphs.flat_map(&:bookmark).each { |b| add_bookmark(para, b) }
        end

        def add_bookmark(para, bookmark)
          # Only document-backed paragraphs can allocate unique bookmark IDs.
          return unless para.allocator

          name = bookmark.id || bookmark.anchor
          return if name.to_s.empty?

          id = para.allocator.alloc_bookmark_id
          para << Wml::BookmarkStart.new(id: id, name: name)
          para << Wml::BookmarkEnd.new(id: id)
        end

        def render_children(children, para, formats)
          children.each_with_index do |child, index|
            next if presentation_copy?(child, children[index + 1])

            render(child, para, formats)
          end
        end

        def render_element(node, para, formats)
          format = FORMATS[node.class]
          formats = formats + [format] if format
          if node.is_a?(Inline::MathElement)
            return add_text_run(para, math_text(node), formats)
          end

          render(content(node), para, formats)
        end

        def content(node)
          return stem_content(node) if stem?(node)
          return plain_content(node) unless node.ordered? && node.element_order

          display_children(node)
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
          !ids.empty? && child.is_a?(Lutaml::Model::Serializable) &&
            child.class.attributes.key?(:id) && ids.include?(child.id)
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

        # Both xref and eref can render as fmt-xref. The outer semx
        # identifies which semantic element the display replaces.
        def presentation_copy?(node, sibling)
          name = SEMX_SOURCES[node.class]
          return false unless name

          element, source = presentation_source(sibling)
          name == element && same_source?(node.id, source)
        end

        def presentation_source(sibling)
          case sibling
          when Inline::SemxElement
            [sibling.element_attr, sibling.source]
          when Inline::FmtStemElement
            ["stem", sibling.semx.first&.source]
          when Inline::FmtConceptElement
            ["concept", sibling.semx.first&.source]
          end
        end

        def same_source?(id, source)
          !id || !source || id == source
        end

        def stem?(node)
          SEMX_SOURCES[node.class] == "stem" ||
            (node.is_a?(Inline::SemxElement) && node.element_attr == "stem")
        end

        def plain_content(node)
          case node
          when TextElements::Asciiml, TextElements::LatexmathElement
            node.value
          when Lutaml::Model::Serializable
            return node.text if node.class.attributes.key?(:text)

            node.content if node.class.attributes.key?(:content)
          end
        end

        # A parsed stem can carry both MathML and the original source.
        def stem_content(node)
          encodings = [node.math, node.asciimath]
          encodings << node.latexmath unless node.is_a?(Inline::SemxElement)
          encoding = encodings.find { |value| !Array(value).empty? }
          return encoding if encoding

          return display_children(node) if node.element_order

          plain_content(node)
        end

        def add_text_run(para, text, formats)
          return if text.empty?

          run = Uniword::Builder::RunBuilder.new
          run.text(text)
          formats.each do |format|
            apply_format(run, format) unless format == :emphasis
          end
          # A Word run has one character style. 強調 takes precedence
          # over links and inline code regardless of nesting order.
          apply_emphasis(run) if formats.include?(:emphasis)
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

        def apply_emphasis(run)
          style = resolver.lookup(:emphasis)
          style ? run.character_style(style) : run.bold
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
