# frozen_string_literal: true

require "yaml"

module Metanorma
  module Jis
    # Rule sets are keyed by their YAML file name without the extension.
    class Rules
      DATA_DIR = File.expand_path("../../../data/jis", __dir__)

      def self.load(name)
        key = name.to_s
        raise ArgumentError, "Invalid rule name" unless /\A\w+\z/.match?(key)

        cache = Ractor.current[:jis_rules] ||= {}
        cache[key] ||= new(File.join(DATA_DIR, "#{key}.yml"))
      end

      attr_reader :entries, :source_version

      def initialize(path)
        data = YAML.safe_load_file(path, freeze: true)
        @entries = data.fetch("entries")
        @source_version = data.fetch("source_version")
      end
    end
  end
end
