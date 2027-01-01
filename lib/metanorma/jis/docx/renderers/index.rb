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
            refs = item.semx.flat_map(&:fmt_xref)
            targets = (refs.empty? ? item.xref : refs).map(&:target)
            targets.select! { |target| bookmark_names.include?(target) }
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

          # Each page xref has its own leading separator. Leave commas in
          # the headword and before a following see-also label intact.
          def term_content(item)
            item.each_mixed_content.with_object([]) do |part, term|
              next if part.is_a?(Inline::FmtNameElement)
              next if part.is_a?(Lists::UnorderedList)

              if page_reference?(part)
                next unless term.last.is_a?(String)

                term[-1] = term.last.sub(/[,，][[:space:]]*\z/, "")
              else
                term << part
              end
            end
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
            para.indent(left: depth * 360) if depth.positive?
            page_references(para, entry.targets) if entry.targets.any?
            para
          end

          def page_references(para, targets)
            para << Wml::Run.new(tab: Wml::Tab.new)
            targets.each_with_index do |target, index|
              para << ", " unless index.zero?
              para << Wml::SimpleField.new(instr: " PAGEREF #{target} ")
            end
          end
        end
      end
    end
  end
end
