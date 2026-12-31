require "spec_helper"

RSpec.describe Metanorma::Jis::I18n do
  subject(:i18n) { described_class.new("ja", "Jpan") }

  it "declares the JIS reading comma for the comma and the enumeration" do
    expect(i18n.punct).to include("comma" => "，", "enum-comma" => "・")
  end

  it "declares the JIS fullwidth range for the dashes" do
    expect(i18n.punct).to include("en-dash" => "～", "number-en-dash" => "～")
  end

  it "declares the JIS curly quotes and their corner nesting" do
    expect(i18n.punct).to include("open-quote" => "“", "close-quote" => "”",
                                  "open-nested-quote" => "『", "close-nested-quote" => "』")
  end

  it "never declares the ideographic comma or the wave dash" do
    expect(i18n.punct.values).not_to include("、", "〜")
  end

  it "writes the cancelled-and-replaced message with the reading comma" do
    expect(i18n.cancelled_and_replaced).to eq("キャンセルされ，%に置き換えられました。")
  end
end
