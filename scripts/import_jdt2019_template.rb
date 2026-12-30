# frozen_string_literal: true

require_relative "import_jdt2026_templates"

source = File.expand_path("../reference-docs/JDT2019/ﾚｲｱｳﾄ/JDT_本文.dotx",
                          __dir__)
destination = File.expand_path("../data/jis/template.docx", __dir__)

# Keep the body, styles, numbering and related parts together. The adapter
# clears the sample content when it loads the document.
Dir.mktmpdir("jdt2019-", File.dirname(destination)) do |dir|
  Jdt2026Templates.import("body", source, output_dir: dir)
  File.rename(File.join(dir, "body.docx"), destination)
end
