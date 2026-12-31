# frozen_string_literal: true

require "spec_helper"

require "kaleidl"

RSpec.describe "the JIS LADL label-style profile" do
  let(:profile_path) do
    File.expand_path("../../lib/metanorma/jis/label_style.lml", __dir__)
  end

  let(:profile) { Kaleidl.load_profile(profile_path).to_h }

  let(:style) do
    profile["instances"].find { |i| i["type"] == "LabelStyle" }
  end

  let(:declared_labellers) do
    profile["instances"]
      .select { |i| i["type"] == "Labeller" }
      .map { |i| "id:#{i['properties']['id']}" }
  end

  it "loads and carries its style name" do
    expect(style["properties"]["name"]).to eq("Jis Label Style")
  end

  it "references the labellers it declares" do
    expect(style["properties"]["labellers"]).to match_array(declared_labellers)
  end

  it "includes the clause, subclause and annex labellers" do
    expect(style["properties"]["labellers"])
      .to include("id:clause_labeller", "id:subclause_labeller",
                  "id:annex_labeller")
  end
end
