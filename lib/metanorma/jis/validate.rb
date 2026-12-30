module Metanorma
  module Jis
    class Validate < Iso::Validate
      LEGAL_ROUTES = %w(article-11 article-12 article-14 article-15).freeze

      TR_TS_TYPES = {
        "technical-report" => ["TR"].freeze,
        "technical-specification" => ["TS type-1", "TS type-2"].freeze,
      }.freeze

      def content_validate(doc)
        super
        editorial_metadata_validate(doc.root)
      end

      def editorial_metadata_validate(root)
        legal_route_validate(root)
        patent_validate(root)
        part_list_validate(root)
        tr_ts_type_validate(root)
      end

      def legal_route_validate(root)
        route = root.at("//bibdata/ext/legal-route") or return
        LEGAL_ROUTES.include?(route.text) or
          @log.add("JIS_4", route, params: [route.text])
      end

      def patent_validate(root)
        root.xpath("//bibdata/ext/patent[holder-name or holder-address]")
          .each do |p|
            p["state"] == "confirmed" and next
            holder = p.at("./holder-name") || p.at("./holder-address")
            @log.add("JIS_5", p, params: [holder.text])
          end
      end

      def part_list_validate(root)
        parts = root.at("//bibdata/ext/parts") or return
        numbers = parts.xpath("./part").map { |p| p["number"].to_i }.sort
        numbers.tally.each do |number, count|
          count > 1 and @log.add("JIS_6", parts, params: [number])
        end
        numbers.uniq.each_cons(2).all? { |a, b| b == a + 1 } or
          @log.add("JIS_7", parts, params: [numbers.uniq.join(", ")])
      end

      def tr_ts_type_validate(root)
        type = root.at("//bibdata/ext/tr-ts-type") or return
        TR_TS_TYPES[@doctype]&.include?(type.text) or
          @log.add("JIS_8", type, params: [type.text, @doctype])
      end

      def doctype_validate(_xmldoc)
        %w(japanese-industrial-standard technical-report
           technical-specification amendment).include? @doctype or
          @log.add("JIS_1", nil, params: [@doctype])
      end

      def script_validate(xmldoc)
        script = xmldoc&.at("//bibdata/script")&.text
        %w(Jpan Latn).include?(script) or
          @log.add("JIS_2", nil, params: [script])
      end

      def schema_file
        "jis.rng"
      end

      # Iso::Validate#validate migrated content checks but dropped the
      # RelaxNG pass; JIS still relies on it for attribute enumerations
      # such as p/@align.
      def validate(doc)
        super
        stripped = formattedstr_strip(doc.dup)
        # Newer Standoc converters defer the namespace until after content checks.
        add_validation_namespace(stripped) if respond_to?(:add_validation_namespace)
        schema_validate(stripped, schema_location)
      end

      def image_name_validate(xmldoc); end
      def norm_bibitem_style(xmldoc); end
      def xrefs_mandate_validate(root); end
    end
  end
end
