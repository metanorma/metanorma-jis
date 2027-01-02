# frozen_string_literal: true

module Metanorma
  module Jis
    module Docx
      module Renderers
        class IndexRenderer < ClauseRenderer
          Wml = Uniword::Wordprocessingml

          Inline = Metanorma::Document::Components::Inline
          Lists = Metanorma::Document::Components::Lists

          Entry = Data.define(:term, :targets, :children) do
            def japanese?
              # A Japanese see/see-also label can follow a Latin headword.
              text = Metanorma::Document::PlainText.call(term)
              headword = text.partition(/[,，]\s/).first
              headword.match?(/[\p{Hiragana}\p{Katakana}\p{Han}]/)
            end
          end

          def render(node)
            registry.section_manager.index_heading
            render_standalone_title(node)
            render_blocks(node)
            render_terms(node.kana_index, node.latin_index)
          end

          private

          # The alphabet headings serve as the titles in JDT_索引.
          def render_standalone_title(node)
            return if node.unordered_lists.any?
            return if node.kana_index.any? || node.latin_index.any?

            title = node.fmt_title || node.title || "用語索引"
            doc << paragraph(title, :index_heading)
          end

          def render_blocks(node)
            child_blocks(node).each do |block|
              if block.is_a?(Lists::UnorderedList)
                render_list(block)
              else
                registry.render(block)
              end
            end
          end

          def render_list(list)
            terms = list.listitem.map { |item| entry(item) }
            render_terms(*terms.partition(&:japanese?))
          end

          # The semx copy of a page xref displays a clause label. Word
          # calculates the page number from its target instead.
          def entry(item)
            targets = item.page_targets.select do |range|
              bookmark_names.include?(range.first)
            end
            children = item.unordered_lists.flat_map(&:listitem)
            Entry.new(term_content(item), targets, children)
          end

          # The index follows the body and annexes. Only the displayed
          # copies of titles and other content have bookmarks in Word.
          # Include table cells, which DocumentRoot#bookmarks skips.
          def bookmark_names
            @bookmark_names ||= doc.model.all_paragraphs
              .flat_map(&:bookmark_starts).to_set(&:name)
          end

          # Strip the separator only from the text directly before a page
          # reference. Its semx copy must not strip a second comma.
          def term_content(item)
            parts = item.each_mixed_content.to_a
            parts.each_with_index.filter_map do |part, index|
              next if non_term?(part)
              next part unless part.is_a?(String)
              next part unless page_reference?(parts[index + 1])

              part.sub(/[,，][[:space:]]*\z/, "")
            end
          end

          def non_term?(part)
            part.is_a?(Inline::FmtNameElement) ||
              part.is_a?(Lists::UnorderedList) || page_reference?(part)
          end

          def page_reference?(part)
            part.is_a?(Inline::XrefElement) ||
              (part.is_a?(Inline::SemxElement) && part.element_attr == "xref")
          end

          def render_terms(kana, latin)
            render_group(kana, "用語索引（五十音順）", :index_kana_term)
            render_group(latin, "用語索引（アルファベット順）", :index_latin_term)
          end

          def render_group(entries, heading, style)
            return if Array(entries).empty?

            registry.section_manager.index_heading
            doc << paragraph(heading, :index_heading)
            registry.section_manager.index_entries
            entries.each { |term| render_entry(term, style) }
          end

          def render_entry(term, style, depth = 0)
            return doc << paragraph(term, style) if term.is_a?(String)

            doc << entry_paragraph(term, style, depth)
            term.children.each do |child|
              render_entry(entry(child), style, depth + 1)
            end
          end

          def entry_paragraph(entry, style, depth)
            para = paragraph(entry.term, style)
            if depth.positive?
              para.indent(left: base_indent(style) + (depth * 360))
            end
            page_references(para, entry.targets) if entry.targets.any?
            para
          end

          # Direct indentation replaces the style's left indent in Word.
          def base_indent(style)
            @base_indents ||= {}
            @base_indents[style] ||= begin
              id = resolver.paragraph_style(style)
              properties = doc.model.styles_configuration.style_by_id(id)&.pPr
              properties&.indentation&.left.to_i
            end
          end

          def page_references(para, targets)
            para << Wml::Run.new(tab: Wml::Tab.new)
            targets.each_with_index do |(start, finish), index|
              para << ", " unless index.zero?
              para << page_field(start)
              next unless bookmark_names.include?(finish)

              para << "–"
              para << page_field(finish)
            end
          end

          def page_field(target)
            Wml::SimpleField.new(instr: " PAGEREF #{target} ")
          end
        end
      end
    end
  end
end
