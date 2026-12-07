# frozen_string_literal: true

require "spec_helper"
require "isodoc/jis"

# The spec path follows the library's isodoc/ directory.
RSpec.describe IsoDoc::Jis::Docx::StyleResolver do # rubocop:disable RSpec/SpecFilePathFormat
  subject(:resolver) { described_class.new }

  {
    definition: "afffffffffffffff5",
    definition_term: "afffffffffffffff5",
    definition_body: "afffffffffffffff5",
    group_heading: "aff5",
    body_text_noindent: "affffffff8",
    layout_spacer: "affffffffffffffffffffffffffff1",
  }.each do |key, style_id|
    it "resolves #{key} to the JDT2026 styleId #{style_id}" do
      expect(resolver.lookup(key)).to eq(style_id)
    end
  end
end
