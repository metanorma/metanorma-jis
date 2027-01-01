# frozen_string_literal: true

require "metanorma-jis"

module Metanorma
  module Jis
    RSpec.describe Rules, "JDT paragraph styles" do
      subject(:rules) { described_class.load(:jdt_styles) }

      def source(name)
        root = File.expand_path("../..", __dir__)
        path = File.join(root, "reference-docs/JDT2026", name)
        File.read(path, encoding: "CP932:UTF-8").split(/[;\r\n]+/)
          .reject(&:empty?)
      end

      # StyleCheck.txt names every style the JDT checker governs, the ones in
      # 利用不可Style.txt included, so the allowed styles are the difference.
      it "takes every forbidden style from the checked ones",
         :aggregate_failures do
        checked = source("StyleCheck.txt")
        forbidden = source("利用不可Style.txt")
        expect([checked.size, forbidden.size]).to eq([530, 83])
        expect(forbidden - checked).to be_empty
        expect(rules.entries["forbidden"]).to eq(forbidden)
      end

      it "allows the checked styles that are not forbidden",
         :aggregate_failures do
        allowed, forbidden = rules.entries.values_at("allowed", "forbidden")
        expect(allowed.size).to eq(447)
        expect(allowed & forbidden).to be_empty
        expect(allowed + forbidden).to match_array(source("StyleCheck.txt"))
      end

      it "pairs each style with the one that follows it",
         :aggregate_failures do
        pairs = rules.entries["next_style"]
        expect(pairs.size).to eq(33)
        expect(pairs.map { |pair| pair.join(",") })
          .to eq(source("Nextstyle.txt"))
      end

      it "identifies the JDT version" do
        expect(rules.source_version).to eq("1.0")
      end
    end
  end
end
