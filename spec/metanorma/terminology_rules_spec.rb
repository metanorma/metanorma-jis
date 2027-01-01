# frozen_string_literal: true

require "metanorma-jis"

module Metanorma
  module Jis
    RSpec.describe Rules, "terminology rules" do
      def rules
        described_class.load(:terminology_rules)
      end

      def jdt_rows
        root = File.expand_path("../..", __dir__)
        path = File.join(root, "reference-docs/JDT2023/Yougolst.txt")
        File.readlines(path, encoding: "CP932:UTF-8", chomp: true)
          .map { |line| line.delete_suffix("\r").split("\t", -1).first(4) }
      end

      def entry(flagged, replacement, note = "")
        { "flagged" => flagged, "replacement" => replacement,
          "note" => note, "flag" => "0" }
      end

      def samples
        [entry("言う", "いう", "…という。“言う”はJISでは用いない。"),
         entry("および", "及び"),
         entry("JIS規格", "JIS", "“JIS規格群”・“JIS規格値”などとはいう"),
         entry("円錐", "円すい"),
         entry("碍子", "がいし", "常用漢字外"),
         entry("押え", "押さえ")]
      end

      it "includes one entry per JDT rule line" do
        expect(rules.entries.size).to eq(jdt_rows.size)
      end

      it "preserves every JDT field verbatim, in order" do
        fields = rules.entries.map do |rule|
          rule.values_at("flagged", "replacement", "note", "flag")
        end
        expect(fields).to eq(jdt_rows)
      end

      it "maps sample terms with their notes" do
        expect(rules.entries).to include(*samples)
      end

      it "identifies the JDT version" do
        expect(rules.source_version).to eq("1.2")
      end
    end
  end
end
