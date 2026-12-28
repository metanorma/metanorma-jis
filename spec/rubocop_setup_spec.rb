# frozen_string_literal: true

require "json"
require "open3"
require "rbconfig"

# Load RuboCop only in the subprocess. Its String#blank? changes XML delimiters.
RSpec.describe "RuboCop" do
  let(:inspection) do
    Open3.capture3(
      RbConfig.ruby, Gem.bin_path("rubocop", "rubocop"),
      "--stdin", "lib/rubocop_smoke.rb", "--format", "json", "--cache", "false",
      stdin_data: "# frozen_string_literal: true\n\nputs \"ok\"\n",
      chdir: File.expand_path("..", __dir__)
    )
  end

  it "loads the repo configuration and inspects Ruby", :aggregate_failures do
    output, errors, status = inspection
    expect(status.success?).to be(true), errors
    expect(JSON.parse(output).fetch("summary").fetch("inspected_file_count"))
      .to eq(1)
  end
end
