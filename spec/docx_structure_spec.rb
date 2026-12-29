# frozen_string_literal: true

require "spec_helper"
require_relative "support/docx_structure"

RSpec.describe DocxStructure do
  let(:commentary) do
    path = File.expand_path("../reference-docs/JDT2019/ﾚｲｱｳﾄ/JDT_解説.dotx",
                            __dir__)
    described_class.new(path)
  end

  it "keeps styles on their own paragraphs and reports absent text" do
    styles = commentary.paragraph_styles(/制定の趣旨\z/, /解説作成は，/, /用語索引/)
    expect(styles).to eq(/制定の趣旨\z/ => ["aff4"], /解説作成は，/ => ["af"],
                         /用語索引/ => [])
  end
end
