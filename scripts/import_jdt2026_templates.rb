require "fileutils"
require "tmpdir"
require "zip"

module Jdt2026Templates
  KEYS = %w[
    cover-jis cover-tr cover-ts cover-amd body body-mod body-amd
    body-amd-no-intl body-amd-intl commentary index
  ].freeze
  SOURCE_DIR = File.expand_path("../reference-docs/JDT2026/ﾚｲｱｳﾄ", __dir__)
  SOURCES = {
    "cover-jis" => "JDT_表紙_JIS.dotx",
    "cover-tr" => "JDT_表紙_TR.dotx",
    "cover-ts" => "JDT_表紙_TS.dotx",
    "cover-amd" => "JDT_表紙_追補.dotx",
    "body" => "JDT_本文.dotx",
    "body-mod" => "JDT_本文_MOD.dotx",
    "body-amd" => "JDT_追補_国際規格指示有り_本文.dotx",
    "body-amd-no-intl" => "JDT_追補_国際規格指示無し_本文.dotx",
    "body-amd-intl" => "JDT_追補_国際規格指示有り_本文.dotx",
    "commentary" => "JDT_解説.dotx",
    "index" => "JDT_索引.dotx",
  }.freeze
  OUTPUT_DIR = File.expand_path("../data/jis/jdt2026", __dir__)
  CONTENT_TYPES = "[Content_Types].xml".freeze
  TEMPLATE_TYPE = "application/vnd.openxmlformats-officedocument.wordprocessingml.template.main+xml".freeze
  DOCUMENT_TYPE = "application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml".freeze

  def self.import(key, source, output_dir: OUTPUT_DIR)
    raise ArgumentError, "Unknown layout key: #{key}" unless KEYS.include?(key)

    FileUtils.mkdir_p(output_dir)
    Dir.mktmpdir("jdt2026-", output_dir) do |dir|
      # RubyZip replaces the archive by renaming it, which needs a closed file on Windows.
      output = File.join(dir, "#{key}.docx")
      FileUtils.cp(source, output)
      convert_content_type(output)
      File.rename(output, File.join(output_dir, "#{key}.docx"))
    end
  end

  def self.convert_content_type(path)
    Zip::File.open(path) do |package|
      manifest = package.read(CONTENT_TYPES)
      converted = manifest.sub(%r{(["'])#{Regexp.escape(TEMPLATE_TYPE)}\1}) do
        "#{Regexp.last_match(1)}#{DOCUMENT_TYPE}#{Regexp.last_match(1)}"
      end
      raise ArgumentError, "Missing DOTX main content type" if converted == manifest

      package.get_output_stream(CONTENT_TYPES) { |entry| entry.write(converted) }
    end
  end
end

if $PROGRAM_NAME == __FILE__
  abort "Usage: ruby #{$PROGRAM_NAME} KEY SOURCE.dotx" unless ARGV.size == 2

  Jdt2026Templates.import(*ARGV)
end
