require "isodoc"
require "metanorma-iso"
require_relative "metadata_ext"

module IsoDoc
  module Jis
    class Metadata < IsoDoc::Iso::Metadata
      include MetadataExt

      def initialize(lang, script, locale, i18n)
        super
        set(:continuationdate, nil) # 継続年月日, not an isodoc date type
      end

      def doctype(isoxml, _out)
        super
        metadata_ext_jis(isoxml)
      end

      def title(isoxml, _out)
        lang = @lang
        %w(en ja).include?(lang) or lang = "ja"
        tp = title_parts(isoxml, lang)
        tn = title_nums(isoxml)
        tp[:main] and set(:doctitlemain, tp[:main].children.to_xml)
        tp[:intro] and set(:doctitleintro, tp[:intro].children.to_xml)
        set(:doctitlepartlabel, title_part_prefix(isoxml, "part", lang))
        tp[:part] and set(:doctitlepart, tp[:part].children.to_xml)
        tn[:amd] and set(:doctitleamdlabel,
                         title_part_prefix(isoxml, "amendment", lang))
        tp[:amd] and set(:doctitleamd, tp[:amd].children.to_xml)
        tn[:corr] and set(:doctitlecorrlabel,
                          title_part_prefix(isoxml, "corrigendum", lang))
        main = compose_title(tp, tn, lang)
        set(:doctitle, main)
      end

      def subtitle(isoxml, _out)
        lang = @lang == "ja" ? "en" : "ja"
        tp = title_parts(isoxml, lang)
        tn = title_nums(isoxml)
        tp[:main] and set(:docsubtitlemain, tp[:main].children.to_xml)
        tp[:intro] and set(:docsubtitleintro, tp[:intro].children.to_xml)
        set(:docsubtitlepartlabel, title_part_prefix(isoxml, "part", lang))
        tp[:part] and set(:docsubtitlepart, tp[:part].children.to_xml)
        tn[:amd] and set(:docsubtitleamdlabel,
                         title_part_prefix(isoxml, "amendment", lang))
        tp[:amd] and set(:docsubtitleamd, tp[:amd].children.to_xml)
        tn[:corr] and set(:docsubtitlecorrlabel,
                          title_part_prefix(isoxml, "corrigendum", lang))
        main = compose_title(tp, tn, lang)
        set(:docsubtitle, main)
      end

      def set_encoded(name, field)
        field or return
        # XML nodes need not be Nokogiri ones; anything but a String is a node
        field = field.text unless field.is_a?(String)
        set(name, @c.encode(field, :hexadecimal))
      end

      def docid(isoxml, _out)
        id = isoxml.at(ns("//bibdata/docidentifier[@type = 'JIS']"))&.text or
          return
        set(:docnumber, id)
        set(:docnumber_undated, id.sub(/:\d{4}$/, ""))
      end

      def bibdate(isoxml, _out)
        isoxml.xpath(ns("//bibdata/date")).each do |d|
          val = Common::date_range(d)
          @lang == "ja" && /^\d+[0-9-]+$/.match?(val) and
            val = @i18n.japanese_date(val)
          set(:"#{d['type'].tr('-', '_')}date", val)
        end
      end

      def docstatus1(isoxml, docstatus, published)
        set(:stage, docstatus.text)
        set(:stage_int, docstatus.text.to_i)
        set(:substage_int, isoxml.at(ns("//bibdata/status/substage"))&.text)
        set(:statusabbr,
            status_abbrev(docstatus["abbreviation"] || "??",
                          isoxml.at(ns("//bibdata/status/substage"))&.text,
                          isoxml.at(ns("//bibdata/status/iteration"))&.text,
                          draft_version(isoxml),
                          isoxml.at(ns("//bibdata/ext/doctype"))&.text))
        !published and set(:stageabbr, docstatus["abbreviation"])
      end

      # Standoc keeps the draft in <version> text; relaton-style XML uses
      # <version><draft>. Accept either so "Pre" stage prefixes apply.
      def draft_version(isoxml)
        isoxml.at(ns("//bibdata/version/draft"))&.text ||
          isoxml.at(ns("//bibdata/version"))&.text
      end

      def version(isoxml, out)
        super
        @lang == "ja" or return
        revdate = if revdate = isoxml.at(ns("//bibdata/date[@type = 'updated']/on"))
                    @i18n.japanese_date(revdate.text)
                  else
                    isoxml.at(ns("//bibdata/date[@type = 'updated']"))&.text
                  end
        set(:revdate, revdate)
        set(:draftinfo, draftinfo(get[:draft], revdate))
      end

      def agency(xml)
        super
        investigative_organisation(xml)
        investigative_committee(xml)
      end

      def extract_role(role, desc)
        <<~XPATH
          //bibdata/contributor[xmlns:role/@type = '#{role}'][xmlns:role/description = '#{desc}' or xmlns:role/description = '#{desc.downcase}']
        XPATH
      end

      def investigative_organisation(xml)
        p = extract_role("authorizer", "Investigative organization")
        org = xml.at(ns("#{p}/organization/name[@language = '#{@lang}']"))
        org ||= xml.at(ns("#{p}/organization/name"))
        if org then set_encoded(:"investigative-organization", org)
        else set(:"investigative-organization", get[:publisher])
        end
      end

      def investigative_committee(xml)
        xpath = extract_role("authorizer", "Investigative committee")
        if o = xml.at(ns("#{xpath}/organization/name"))
          set_encoded(:"investigative-committee", o)
        elsif p = xml.at(ns("#{xpath}/person"))
          investigative_committee_person(p)
        end
      end

      def investigative_committee_person(person)
        n = extract_person_names([person])
        pos = person.at(ns("./affiliation/name")) || @i18n.chairperson
        org = person.at(ns("./affiliation/organization/name"))
        set_encoded(:"investigative-committee", org)
        unless n.empty?
          set_encoded(:"investigative-committee-representative-role", pos)
          set(:"investigative-committee-representative-name", n.first)
        end
      end
    end
  end
end
