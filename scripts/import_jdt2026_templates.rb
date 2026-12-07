require "fileutils"
require "tempfile"
require "zip"

module Jdt2026Templates
  KEYS = %w[
    cover-jis cover-tr cover-ts cover-amd body body-mod body-amd
    body-amd-no-intl body-amd-intl commentary index
  ].freeze
  OUTPUT_DIR = File.expand_path("../data/jis/jdt2026", __dir__)
  CONTENT_TYPES = "[Content_Types].xml".freeze
  TEMPLATE_TYPE = "application/vnd.openxmlformats-officedocument.wordprocessingml.template.main+xml".freeze
  DOCUMENT_TYPE = "application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml".freeze

  def self.import(key, source, output_dir: OUTPUT_DIR)
    raise ArgumentError, "Unknown layout key: #{key}" unless KEYS.include?(key)

    FileUtils.mkdir_p(output_dir)
    Tempfile.create(["jdt2026-", ".docx"], output_dir) do |output|
      FileUtils.cp(source, output.path)
      convert_content_type(output.path)
      File.rename(output.path, File.join(output_dir, "#{key}.docx"))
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
