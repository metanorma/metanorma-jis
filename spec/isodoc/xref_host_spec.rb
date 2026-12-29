require "spec_helper"

RSpec.describe IsoDoc::Jis::XrefHost do
  subject(:host) { described_class.new({ language: "ja", script: "Jpan" }) }

  it "does not depend on a Word converter" do
    names = described_class.ancestors.map(&:to_s)
    expect(names.grep(/WordConvert/)).to be_empty
  end

  it "keeps the ISO and JIS conversion helpers", :aggregate_failures do
    expect(host).to be_a(IsoDoc::Iso::BaseConvert)
    expect(host).to be_a(IsoDoc::Jis::BaseConvert)
    expect(host.method(:metadata_init).owner).to eq(IsoDoc::Jis::Init)
  end
end
