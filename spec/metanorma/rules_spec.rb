# frozen_string_literal: true

require "metanorma-jis"

module Metanorma
  module Jis
    RSpec.describe Rules do
      subject(:rules) { described_class.load(:notation_rules) }

      let(:lines) do
        root = File.expand_path("../..", __dir__)
        path = File.join(root, "reference-docs/JDT2023/unconditional.txt")
        File.readlines(path, encoding: "CP932:UTF-8", chomp: true)
      end

      it "includes one entry per JDT rule line" do
        expect(rules.entries.size).to eq(lines.size)
      end

      it "preserves every JDT pair in order, including surrounding spaces" do
        pairs = lines.map { |line| line.split("\t").first(2) }
        expect(rules.entries.to_a).to eq(pairs)
      end

      it "maps units, symbols, company names and conjunctions" do
        expect(rules.entries).to include(
          "㎜" => "mm", "№" => "No.", "（株）" => "株式会社",
          "及び/又は" => "及び／又は"
        )
      end

      it "identifies the JDT version" do
        expect(rules.source_version).to eq("1.2")
      end

      it "memoises each file by name" do
        expect(described_class.load("notation_rules")).to equal(rules)
      end
    end
  end
end
