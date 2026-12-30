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

      # 統合 and 分割; 廃止 is the inherited obsoletes
      def relaton_relations
        super + %w[merges splits]
      end

      COVER_FIELDS = %w[classification investigative-organization-chair
                        investigative-committee-chair].freeze

      def metadata_ext(node, xml)
        super
        metadata_ext_jis(node, xml)
        COVER_FIELDS.each do |field|
          add_noko_elem(xml, field, node.attr(field))
        end
        add_noko_elem(xml, "same-year-revision", revision_same_year?(node).to_s)
      end

      def metadata_ext_jis(node, xml)
        add_noko_elem(xml, "revision-type", node.attr("revision-type"))
        add_noko_elem(xml, "legal-route", node.attr("legal-route"))
        metadata_association_standard(node, xml)
        metadata_repeated(node, xml, "proposer")
        add_noko_elem(xml, "tr-ts-type", node.attr("tr-ts-type"))
        metadata_repeated(node, xml, "competent-minister")
        metadata_drafters(node, xml)
        metadata_patents(node, xml)
        metadata_parts(node, xml)
      end

      # The suffixes "", "_2", "_3"... for which any of attrs is given
      def attr_suffixes(node, *attrs)
        ret = []
        suffix = ""
        while attrs.any? { |a| node.attr("#{a}#{suffix}") }
          ret << suffix
          suffix = "_#{ret.size + 1}"
        end
        ret
      end

      # The attribute value, treating an empty one as absent
      def given_attr(node, name)
        value = node.attr(name)
        value unless value.to_s.empty?
      end

      def metadata_repeated(node, xml, attr)
        attr_suffixes(node, attr).each do |i|
          add_noko_elem(xml, attr, node.attr("#{attr}#{i}"))
        end
      end

      # :association-standard: identifier, name (the name is optional)
      def metadata_association_standard(node, xml)
        value = given_attr(node, "association-standard") or return
        id, name = value.split(/,\s*/, 2)
        type = id[/\A([A-Z]+)\s/, 1]
        xml.send :"based-on-association-standard" do |a|
          add_noko_elem(a, "docidentifier", id, **attr_code(type: type))
          add_noko_elem(a, "name", name)
        end
      end

      def metadata_drafters(node, xml)
        attr_suffixes(node, "drafter").each do |i|
          given_attr(node, "drafter#{i}") and metadata_drafter(node, xml, i)
        end
      end

      # Plain text, unless an address or phone is given
      def metadata_drafter(node, xml, idx)
        name = node.attr("drafter#{idx}")
        address = given_attr(node, "drafter-address#{idx}")
        phone = given_attr(node, "drafter-phone#{idx}")
        address || phone or return add_noko_elem(xml, "drafter", name)
        xml.drafter do |d|
          add_noko_elem(d, "name", name)
          add_noko_elem(d, "address", address)
          add_noko_elem(d, "phone", phone)
        end
      end

      # One notice per patent holder; :patent-state: alone gives one notice
      # without a holder
      def metadata_patents(node, xml)
        suffixes = attr_suffixes(node, "patent-holder",
                                 "patent-holder-address")
        suffixes.empty? and suffixes = [""]
        suffixes.each { |i| metadata_patent(node, xml, i) }
      end

      # A holder without its own :patent-state_N: takes :patent-state:.
      # The schema requires a state, so there is no notice without one
      def metadata_patent(node, xml, idx)
        holder = given_attr(node, "patent-holder#{idx}")
        address = given_attr(node, "patent-holder-address#{idx}")
        state = given_attr(node, "patent-state#{idx}") ||
          given_attr(node, "patent-state")
        unless state
          (holder || address) and
            @log.add("JIS_3", nil, params: [holder || address])
          return
        end
        xml.patent(**attr_code(state: state)) do |p|
          add_noko_elem(p, "holder-name", holder)
          add_noko_elem(p, "holder-address", address)
        end
      end

      # :part-title-N: and :part-title-N-en:, where N is the part number
      def metadata_parts(node, xml)
        numbers = node.attributes.keys
          .filter_map { |k| k.to_s[/\Apart-title-(\d+)(?:-en)?\z/, 1] }
          .uniq.sort_by(&:to_i)
          .select do |n|
            given_attr(node, "part-title-#{n}") ||
              given_attr(node, "part-title-#{n}-en")
          end
        numbers.empty? and return
        xml.parts do |parts|
          numbers.each { |n| metadata_part(node, parts, n) }
        end
      end

      def metadata_part(node, xml, number)
        xml.part(number: number) do |p|
          add_noko_elem(p, "title-ja", node.attr("part-title-#{number}"))
          add_noko_elem(p, "title-en", node.attr("part-title-#{number}-en"))
        end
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
