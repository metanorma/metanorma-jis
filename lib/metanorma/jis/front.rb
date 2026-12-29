require "pubid"
require "pubid/jis"

module Metanorma
  module Jis
    module Front
      def org_abbrev
        super.merge("Japanese Industrial Standards" => "JIS")
      end

      def default_publisher
        "JIS"
      end

      def committee_contributors(node, xml, default, opt); end

      def datetypes
        super + %w[gazette publication continuation expiry]
      end

      COVER_FIELDS = %w[competent-minister drafter proposer classification
                        investigative-organization-chair
                        investigative-committee-chair].freeze

      def metadata_ext(node, xml)
        super
        COVER_FIELDS.each do |field|
          add_noko_elem(xml, field, node.attr(field))
        end
        add_noko_elem(xml, "same-year-revision", revision_same_year?(node).to_s)
      end

      def metadata_publisher(node, xml)
        [{ source: ["publisher", "pub"], role: "publisher", default: pub_hash },
         { role: "authorizer",
           source: ["investigative-organization"],
           desc: "Investigative organization" },
         { role: "authorizer",
           source: ["investigative-committee"],
           desc: "Investigative committee" }].each do |o|
          org_contributor(node, xml, o)
        end
      end

      def org_author(node, xml)
        if node.attr("corporate-author")
          org_contributor(node, xml, { source: ["corporate-author"],
                                       role: "author" })
        else
          org_contributor(node, xml,
                          { source: ["publisher", "pub"], role: "author",
                            default: pub_hash })
        end
      end

      LANGS = %w[ja en].freeze

      def pub_hash
        { "ja" => "日本工業規格", "en" => "Japanese Industrial Standards" }
      end

      def org_organization(node, xml, org)
        organization(xml, { name: org[:name], abbr: org[:abbr] }.compact,
                     node, !multiling_docattr(node, "publisher", "", LANGS))
        org_address(org, xml)
        org_logo(xml, org[:logo])
      end

      def org_attrs_parse(node, opts)
        source = opts[:source]&.detect { |s| node.attr(s) }
        source ||= opts[:source]&.detect do |s|
          LANGS.detect { |l| node.attr("#{s}-#{l}") }
        end
        org_attrs_simple_parse(node, opts, source) ||
          org_attrs_complex_parse(node, opts, source)
      end

      def org_attrs_complex_parse(node, opts, source)
        i = 1
        suffix = ""
        ret = []
        while multiling_docattr(node, source, suffix, LANGS)
          ret << extract_org_attrs_complex(node, opts, source, suffix)
          i += 1
          suffix = "_#{i}"
        end
        ret
      end

      def multiling_docattr(node, attr, suffix, langs)
        node.nil? and return nil
        ret = node.attr(attr + suffix) and return ret
        ret = langs.each_with_object({}).each do |l, m|
          x = node.attr("#{attr}-#{l}#{suffix}") and m[l] = x
        end
        ret.empty? and return nil
        compact_blank(ret)
      end

      def extract_org_attrs_complex(node, opts, source, suffix)
        compact_blank({ name: multiling_docattr(node, source, suffix, LANGS),
                        role: opts[:role], desc: opts[:desc],
                        abbr: multiling_docattr(node, "#{source}-abbr", suffix, LANGS),
                        logo: multiling_docattr(node, "#{source}_logo", suffix, LANGS) })
          .merge(extract_org_attrs_address(node, opts, suffix))
      end

      def extract_org_attrs_address(node, opts, suffix)
        %w[address phone fax email uri].each_with_object({}) do |a, m|
          opts[:source]&.each do |s|
            p = multiling_docattr(node, "#{s}-#{a}", suffix, LANGS) and
              m[a.to_sym] = p
          end
        end
      end

      def multiling_noko_value(value, tag, xml)
        if value.is_a?(Hash)
          value.each do |k, v|
            add_noko_elem(xml, tag, v, language: k)
          end
        elsif value.is_a?(Array)
          value.each { |a| add_noko_elem(xml, tag, a) }
        else add_noko_elem(xml, tag, value)
        end
      end

      def organization(xml, org, node = nil, default_org = nil)
        org.is_a?(Hash) && org[:name] or org = { name: org }
        abbrevs = org_abbrev
        name_str = org[:name].is_a?(Hash) ? org[:name]["en"] : org[:name]
        n = abbrevs.invert[org[:name]] and org = { name: n, abbr: org[:name] }
        multiling_noko_value(org[:name], "name", xml)
        default_org && a = multiling_docattr(node, "subdivision", "", LANGS) and
          multiling_noko_value(a, "subdivision", xml)
        abbr = org[:abbr]
        abbr ||= org_abbrev[name_str]
        default_org && b = node&.attr("subdivision-abbr") and abbr = b
        add_noko_elem(xml, "abbreviation", abbr)
      end

      def copyright_parse(node)
        opt = { source: ["copyright-holder", "publisher", "pub"],
                role: "publisher", default: pub_hash }
        ret = org_attrs_parse(node, opt)
        ret.empty? and ret = [{ name: "-" }]
        ret
      end

      def title(node, xml)
        %w[en ja].each do |lang|
          title_full(node, xml, lang)
          %w[intro main part].each do |w|
            title_component(node, xml, lang, { name: w, abbr: w })
          end
          @amd and title_component(node, xml, lang,
                                   { name: "amendment", abbr: "amd" })
          title_nums(node, xml, lang)
        end
      end

      def metadata_id_docidentifier(node, xml)
        add_noko_elem(xml, "docidentifier", node.attr("docidentifier").sub(/^JIS /, ""),
                      primary: "true",
                      boilerplate: true,
                      type: metadata_id_primary_type(node))
      end

      def metadata_id_primary_type(node)
        "JIS"
      end

      def get_typeabbr(node, amd: false)
        amd || node.attr("amendment-number") and return :amd
        case doctype(node)
        when "technical-report" then :tr
        when "technical-specification" then :ts
        when "amendment" then :amd
        end
      end

      def base_pubid
        Pubid::Jis::Identifier
      end

      def iso_id_params_core(node)
        pub = iso_id_pub(node)
        ret = { number: node.attr("docnumber") || "0",
                part: node.attr("partnumber"),
                series: node.attr("docseries"),
                revision_same_year: revision_same_year?(node),
                language: node.attr("language") == "en" ? "E" : nil,
                type: get_typeabbr(node),
                publisher: pub[0], copublisher: pub[1..] }.compact
        ret[:copublisher].empty? and ret.delete(:copublisher)
        compact_blank(ret)
      end

      def revision_same_year?(node)
        flag = node.attr("same-year-revision") || node.attr("revision-same-year")
        flag && flag != "false"
      end

      def iso_id_params_add(node)
        ret = { number: node.attr("amendment-number"),
                year: iso_id_year(node) }
        compact_blank(ret)
      end

      def orig_id_parse(orig)
        Pubid::Jis::Identifier.parse(orig)
      end

      def iso_id_out(xml, params)
        id = iso_id_default(params).to_s(with_publisher: false)
        # Pubid's reaffirmed suffix follows the year, not the number.
        id = id.sub(/(?=:\d)/, "R") if params[:revision_same_year]
        add_noko_elem(xml, "docidentifier", id.strip.squeeze(" "),
                      type: "JIS", primary: "true")
      end

      # pubid 2 dropped `Identifier.create`; construct the typed JIS
      # identifier directly. `params` is the legacy hash produced by
      # iso_id_params_core / iso_id_params_add / iso_id_params_resolve.
      def iso_id_default(params)
        if params[:base] || params[:type] == :amd
          jis_supplement_pubid(params)
        else
          jis_single_pubid(params)
        end
      end

      def jis_single_pubid(params)
        klass = case params[:type]
                when :tr then Pubid::Jis::Identifiers::TechnicalReport
                when :ts then Pubid::Jis::Identifiers::TechnicalSpecification
                else Pubid::Jis::Identifiers::JapaneseIndustrialStandard
                end
        attrs = { series: params[:series],
                  number: params[:number].to_s,
                  parts: params[:part] ? Array(params[:part]) : params[:parts],
                  year: params[:year],
                  language: params[:language] }.compact
        klass.new(**attrs)
      end

      def jis_supplement_pubid(params)
        klass = case params[:type]
                when :cor then Pubid::Jis::Identifiers::Corrigendum
                when :exp, :explanation then Pubid::Jis::Identifiers::Explanation
                else Pubid::Jis::Identifiers::Amendment
                end
        base = params[:base] || jis_single_pubid(params)
        attrs = { base: base,
                  number: params[:number] && params[:number].to_i,
                  year: params[:year] && params[:year].to_i }.compact
        klass.new(**attrs)
      end

      def personal_author(node, xml)
        ::Metanorma::Standoc::Converter.instance_method(:personal_author).bind(self)
          .call(node, xml)
      end
    end
  end
end
