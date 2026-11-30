# frozen_string_literal: true

require "spec_helper"

require "kaleidl"

RSpec.describe "the JIS LADL label-style profile" do
  it "loads and carries its style name" do
    path = File.expand_path("../../lib/metanorma/jis/label_style.lml", __dir__)
    profile = Kaleidl.load_profile(path)
    expect(profile.style.name).to eq("Jis Label Style")
  end
end
