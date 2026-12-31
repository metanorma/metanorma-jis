# frozen_string_literal: true

require "spec_helper"

RSpec.describe "metanorma-jis runtime dependencies", type: :feature do
  let(:gemspec) do
    path = File.expand_path("../metanorma-jis.gemspec", __dir__)
    Gem::Specification.load(path)
  end

  def accepts_uniword?(version)
    dependency = gemspec.runtime_dependencies.find do |gem|
      gem.name == "uniword"
    end
    dependency.requirement.satisfied_by?(Gem::Version.new(version))
  end

  it "requires the Uniword body reset and section builder APIs for DOCX",
     :aggregate_failures do
    expect(accepts_uniword?("1.7.18")).to be(false)
    expect(accepts_uniword?("1.7.19")).to be(true)
    expect(accepts_uniword?("1.8.0")).to be(true)
    expect(accepts_uniword?("2.0.0")).to be(false)
  end
end
