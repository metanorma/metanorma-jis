module Metanorma
  module Jis
    module Log
      JIS_LOG_MESSAGES = {
        # rubocop:disable Naming/VariableNumber
        "JIS_1": { category: "Document Attributes",
                   error: "%s is not a recognised document type",
                   severity: 2 },
        "JIS_2": { category: "Document Attributes",
                   error: "%s is not a recognised script",
                   severity: 2 },
        "JIS_3": { category: "Document Attributes",
                   error: "Patent notice for %s omitted: no :patent-state:",
                   severity: 2 },
        "JIS_4": { category: "Document Attributes",
                   error: "%s is not a recognised legal route: use " \
                          "article-11, article-12, article-14 or article-15",
                   severity: 2 },
        "JIS_5": { category: "Document Attributes",
                   error: "Patent holder %s requires patent state confirmed",
                   severity: 2 },
        "JIS_6": { category: "Document Attributes",
                   error: "Part number %s is repeated in the part list",
                   severity: 2 },
        "JIS_7": { category: "Document Attributes",
                   error: "Part numbers %s are not consecutive",
                   severity: 2 },
        "JIS_8": { category: "Document Attributes",
                   error: "TR/TS type %s is not consistent with document " \
                          "type %s",
                   severity: 2 },
      }.freeze
      Ractor.make_shareable(JIS_LOG_MESSAGES)
      # rubocop:enable Naming/VariableNumber

      def log_messages
        super.merge(JIS_LOG_MESSAGES)
      end
    end
  end
end
