module IsoDoc
  module Jis
    # The JIS editorial metadata of bibdata/ext
    module MetadataExt
      EXT = "//bibdata/ext/".freeze

      def metadata_ext_jis(xml)
        %w(revision-type legal-route tr-ts-type).each { |n| ext_coded(xml, n) }
        %w(proposer competent-minister).each do |n|
          set(n.tr("-", "_").to_sym, xml.xpath(ns(EXT + n)).map(&:text))
        end
        set(:association_standard, ext_association_standard(xml))
        set(:drafter, ext_drafters(xml))
        set(:patents, ext_patents(xml))
        set(:parts, ext_entries(xml, "parts/part"))
      end

      # The value, and its printed label under <name>_display
      def ext_coded(xml, name)
        value = xml.at(ns(EXT + name))&.text or return
        key = name.tr("-", "_")
        set(key.to_sym, value)
        set(:"#{key}_display", @labels.dig("#{key}_dict", value))
      end

      def ext_association_standard(xml)
        a = xml.at(ns("#{EXT}based-on-association-standard")) or return
        ext_fields(a)
      end

      def ext_entries(xml, path)
        xml.xpath(ns(EXT + path)).map { |e| ext_fields(e) }
      end

      # A drafter given as plain text has only a name
      def ext_drafters(xml)
        xml.xpath(ns("#{EXT}drafter")).map do |d|
          d.elements.empty? ? { "name" => d.text } : ext_fields(d)
        end
      end

      def ext_patents(xml)
        xml.xpath(ns("#{EXT}patent")).map do |p|
          ext_fields(p).merge(
            "state" => p["state"],
            "state_display" => @labels.dig("patent_state_dict", p["state"]),
          )
        end
      end

      # Child elements and the part number, with string keys for Liquid
      def ext_fields(elem)
        ret = elem.elements.to_h { |c| [c.name.tr("-", "_"), c.text] }
        elem["number"] and ret["number"] = elem["number"]
        ret
      end
    end
  end
end
