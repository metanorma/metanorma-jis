require "rhoella"

module IsoDoc
  module Jis
    class PresentationXMLConvert < IsoDoc::Iso::PresentationXMLConvert
      def inline(docxml)
        halfwidth_alphanumerics(docxml)
        super
        strong(docxml)
      end

      # Bibliography labels contain rendered document identifiers.
      HALFWIDTH_EXCLUSIONS = %w(sourcecode code tt stem math pre bibdata
                                docidentifier biblio-tag).freeze
      MATHML_NAMESPACE = "http://www.w3.org/1998/Math/MathML".freeze

      def halfwidth_alphanumerics(docxml)
        docxml.xpath("//text()").each do |text|
          content = text.text
          /[０-９Ａ-Ｚａ-ｚ]/.match?(content) or next
          next unless japanese_text?(text) && !halfwidth_excluded?(text)

          text.content = content.tr("０-９Ａ-Ｚａ-ｚ", "0-9A-Za-z")
        end
      end

      def japanese_text?(text)
        ancestor = text.at_xpath("ancestor::*[@lang or @xml:lang][1]")
        lang = ancestor ? (ancestor["lang"] || ancestor["xml:lang"]) : @lang
        lang == "ja"
      end

      def halfwidth_excluded?(text)
        text.ancestors.any? do |ancestor|
          next false unless ancestor.element?

          HALFWIDTH_EXCLUSIONS.include?(ancestor.name) ||
            ancestor.namespace&.href == MATHML_NAMESPACE
        end
      end

      JPAN = "\\p{Hiragana}\\p{Katakana}\\p{Han}".freeze
      JPAN_BOLD = "<span style='font-family:\"MS Gothic\"'>".freeze

      def strong(docxml)
        docxml.xpath(ns("//strong")).each do |x|
          (x.children.size == 1 && x.children.first.text?) or next # too hard
          x.replace(strong1(x.text))
        end
      end

      def strong1(text)
        jpan = /^[#{JPAN}]/o.match?(text[0])
        ret = jpan ? JPAN_BOLD : "<strong>"
        text.chars.each do |n|
          new = /^[#{JPAN}]/o.match?(n)
          jpan && !new and ret += "</span><strong>"
          !jpan && new and ret += "</strong>#{JPAN_BOLD}"
          ret += n
          jpan = new
        end
        ret += /[#{JPAN}]/o.match?(text[-1]) ? "</span>" : "</strong>"
        ret
      end

      def admits(elem)
        elem.xpath(ns(".//semx[@element = 'admitted']")).each do |t|
          t.previous = @i18n.l10n("#{@i18n.admitted}: ")
        end
      end

      def strip_para(node)
        node.children.to_xml.gsub(%r{</?p( [^>]*)?>}, "")
      end

      def contains_para?(text)
        /\([^()]+\)|（[^（）].+）/.match?(text)
      end

      def source1_label(elem, sources, ancestor)
        elem.children = if ancestor == :table
                          l10n("#{@i18n.source}: #{esc sources}")
                        elsif contains_para?(sources)
                          l10n("[#{@i18n.source}: #{esc sources}]")
                        else
                          l10n("(#{@i18n.source}: #{esc sources})")
                        end
      end

      def bibdata_i18n(bibdata)
        super
        date_translate(bibdata)
      end

      def date_translate(bibdata)
        @lang == "ja" or return
        bibdata.xpath(ns("./date")).each do |d|
          d.children = date_translate1(d.text)
        end
      end

      def date_translate1(date)
        ja = @autonumbering_style == :japanese
        @i18n.japanese_date(date.strip, japanese_numbering: ja)
      end

      def edition_integer?(bibdata)
        x = bibdata.at(ns("./edition[not(@language) or @language = '']"))
        x or return
        /^\d+$/.match?(x.text) or return
        num = x.text.to_i
        @autonumbering_style == :japanese and
          num = Rhoella.spellout(num, locale: "ja", ruleset: "spellout-numbering")
        x.next =
          %(<edition language="#{@lang}" numberonly="true">#{num}</edition>)
        num
      end

      def convert1(xml, filename, dir)
        j = xml.at(ns("//metanorma-extension/presentation-metadata/" \
                      "autonumbering-style"))&.text
        j ||= "arabic"
        @autonumbering_style = j.to_sym
        @xrefs.autonumbering_style = j.to_sym
        super
      end

      # ext/drafter/address is plain text, not a structured postal address,
      # which precomposing would empty
      def address_precompose(bib)
        bib.xpath(ns("//bibdata//address")).each do |b|
          next if b.parent.name == "drafter" || b.at(ns("./formattedAddress"))

          x = address_precompose1(b)
          b.children = "<formattedAddress>#{x}</formattedAddress>"
        end
      end

      def localized_strings(docxml)
        super
        a = docxml.at(ns("//localized-strings")) or return
        ret = (0..1000).map do |i|
          n = Rhoella.spellout(i, locale: "ja", ruleset: "spellout-numbering")
          "<localized-string key='#{i}' language='ja'>#{n}</localized-string>"
        end.join("\n")
        a << ret
      end

      def figure_fn(elem)
        fnotes = elem.xpath(ns(".//fn")) - elem.xpath(ns("./name//fn")) -
          elem.xpath(ns("./fmt-name//fn"))
        ret = footnote_collect(fnotes)
        f = footnote_container(fnotes, ret) and elem << f
      end

      def table_fn(elem)
        fnotes = elem.xpath(ns(".//fn"))
        ret = footnote_collect(fnotes)
        f = footnote_container(fnotes, ret) and elem << f
      end

      def omit_docid_prefix(prefix)
        prefix.nil? || prefix.empty? and return true
        super || %w(JIS).include?(prefix)
      end

      def fn_ref_label(fnote)
        if fnote.ancestors("table, figure").empty? ||
            !fnote.ancestors("figure").empty? &&
                !fnote.ancestors("name, fmt-name").empty?
          "<sup>#{fn_label(fnote)}</sup>"
        else
          "<sup>#{fn_label(fnote)}" \
            "<span class='fmt-label-delim'>)</span></sup>"
        end
      end

      def fn_body_label(fnote)
        if fnote.ancestors("table, figure").empty? ||
            !fnote.ancestors("figure").empty? &&
                !fnote.ancestors("name, fmt-name").empty?
          "<sup>#{fn_label(fnote)}</sup>"
        else
          spc = %w(zh ja ko).include?(@lang) ? "" : " "
          "#{@i18n.table_footnote}#{spc}<sup>#{fn_label(fnote)}" \
            "<span class='fmt-label-delim'>)</span></sup>"
        end
      end

      def table_footnotes(docxml)
        docxml.xpath(ns("//table//fn"))
      end

      # if termsource xref has no SDO identifier, cite instead by full reference
      def anchor_linkend(node, linkend)
        node.name == "fmt-origin" && fmt_origin_cite_full?(node) and
          node["style"] ||= "short"
        super
      end

      def fmt_origin_cite_full?(elem)
        sem_xml_descendant?(elem) and return
        id = elem["bibitemid"] or return
        b = @bibitem_lookup[id] or return
        !b.at(ns(<<~XPATH))
          ./docidentifier[not(#{SERIAL_NUM_DOCID} or @scope = 'biblio-tag' or @type = 'metanorma' or @type = 'metanorma-ordinal' or @type='title')]
        XPATH
      end

      JIS_READING_COMMA = "，"

      def termsource_join_delim(_elem)
        @lang == "ja" ? JIS_READING_COMMA : "; "
      end

      def source_join_delim(_elem)
        @lang == "ja" ? JIS_READING_COMMA : "; "
      end

      def termsource_mod_text_delim(_elem)
        @lang == "ja" ? "，" : ", "
      end

      def termsource_modification(elem)
        elem.xpath(".//text()[normalize-space() = '']").each(&:remove)
        origin = elem.at(ns("./origin"))
        mod = elem.at(ns("./modification"))
        s = termsource_status(elem["status"])
        mod && elem["status"] == "modified" and s = @i18n.modified_detail
        s and origin.next = l10n(", #{s}", @lang, @script,
                                 { prev: origin.text })
        mod or return
        termsource_add_modification_text(mod)
      end

      def termsource_label(elem, sources)
        if contains_para?(sources)
          elem.replace(l10n("[#{@i18n.source}: #{esc sources}]"))
        else
          elem.replace(l10n("(#{@i18n.source}: #{esc sources})"))
        end
      end

      def bracketed_refs_processing(docxml); end

      def short_style_origin(docxml); end

      def norm_ref_entry_code(_ordinal, ids, _standard, datefn, bib)
        delim = bib.at(ns("./language"))&.text == "ja" ? "&#x3000;" : "<esc>,</esc> "
        ret = (ids[:ordinal] || ids[:content] || ids[:metanorma] || ids[:sdo]).to_s
        ret = esc(ret)
        (ids[:ordinal] || ids[:content] || ids[:metanorma]) && ids[:sdo] and
          ret += "#{delim}<strong>#{esc ids[:sdo]}</strong>"
        !ids[:ordinal] && !ids[:content] && !ids[:metanorma] && ids[:sdo] and
          ret = "<strong>#{ret}</strong>"
        ret += datefn
        ret.empty? and return ret
        ids[:sdo] and ret += delim
        ret.sub(delim, "").strip.empty? and return ""
        ret
      end

      def biblio_ref_entry_code(ordinal, ids, _standard, datefn, bib)
        delim = bib.at(ns("./language"))&.text == "ja" ? "&#x3000;" : "<esc>,</esc> "
        ret = esc(ids[:ordinal]) || esc(ids[:content]) || esc(ids[:metanorma]) || "[#{esc ordinal.to_s}]"
        if ids[:sdo] && !ids[:sdo].empty?
          ret = prefix_bracketed_ref(ret)
          ret += "#{esc ids[:sdo]}#{datefn}#{delim}"
        else
          ret = prefix_bracketed_ref("#{ret}#{datefn}")
        end
        ret
      end

      def url_note_process(_data)
        ""
      end

      def edition_translate_iso(bibdata); end

      include Init
      include PresentationSection
      include PresentationList
      include PresentationTable
    end
  end
end
