# frozen_string_literal: true

module Metanorma
  module Jis
    module Docx
      module Renderers
        class IndexRenderer < ClauseRenderer
          Wml = Uniword::Wordprocessingml

          Entry = Data.define(:term, :targets) do
            def japanese?
              term.match?(/[\p{Hiragana}\p{Katakana}\p{Han}]/)
            end
          end

          def render(node)
            registry.section_manager.index_heading
            doc << paragraph(index_title(node), :index_heading)
            render_blocks(node)
            render_terms(node.kana_index, node.latin_index)
          end

          private

          def index_title(node)
            return "用語索引" if node.unordered_lists.any?

            title = extract_title(node).to_s.strip
            title.empty? ? "用語索引" : title
          end

          def render_blocks(node)
            child_blocks(node).each do |block|
              if block.is_a?(Metanorma::Document::Components::Lists::UnorderedList)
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

          # Presentation XML appends a comma and a page xref to the term.
          # Its semx copy contains the clause label, not a paginated locator.
          def entry(item)
            term = item.each_mixed_content.grep(String).join.strip
            refs = item.semx.flat_map(&:fmt_xref)
            targets = (refs.empty? ? item.xref : refs).map(&:target)
            term = term.sub(/[,，[:space:]]+\z/, "") if targets.any?
            Entry.new(term, targets)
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

          def render_entry(entry, style)
            return doc << paragraph(entry, style) if entry.is_a?(String)

            para = paragraph(entry.term, style)
            page_references(para, entry.targets) if entry.targets.any?
            doc << para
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
