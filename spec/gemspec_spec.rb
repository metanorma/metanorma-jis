# frozen_string_literal: true

RSpec.describe "JIS gem contents", type: :feature do
  it "ships the section layouts without generated test output",
     :aggregate_failures do
    path = File.expand_path("../metanorma-jis.gemspec", __dir__)
    files = Gem::Specification.load(path).files
    expect(files).to include("data/jis/sections.zip")
    expect(files.grep(/\Atest\./)).to be_empty
    expect(files).not_to include(".diagnostics.json")
  end
end
