# frozen_string_literal: true

require "spec_helper"
require "metanorma/jis"
require "tmpdir"
require "uniword"

# rubocop:disable-next RSpec/SpecFilePathFormat
RSpec.describe Metanorma::Jis::Docx::Adapter do
  def paragraphs_for(fixture)
    source = File.expand_path("../../../fixtures/#{fixture}", __dir__)
    Dir.mktmpdir do |dir|
      output = File.join(dir, "jis.docx")
      described_class.new.convert(source, output)
      Uniword::DocumentFactory.from_file(output).body.paragraphs
    end
  end

  def body_opening(paragraphs)
    page_break = paragraphs.index do |paragraph|
      paragraph.runs.any? do |run|
        Array(run.break).any? { |br| br.type == "page" }
      end
    end
    paragraphs.drop(page_break + 1).first(4).map { |p| [p.text, p.style] }
  end

  let(:expected_opening) do
    [
      ["追補1の序文", "affffffffa"],
      ["X 0001:2020を，次のように改正する。", "af"],
      ["", "af6"],
      ["（以下，改正内容）", "af"],
    ]
  end

  it "opens the amendment body with the four JDT paragraphs in order" do
    paragraphs = paragraphs_for("jis_amendment.xml")
    expect(body_opening(paragraphs)).to eq(expected_opening)
  end

  it "omits the 序文 paragraph for an ordinary standard" do
    styles = paragraphs_for("jis_sample.xml").map(&:style)
    expect(styles).not_to include("affffffffa")
  end
end
