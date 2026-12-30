# frozen_string_literal: true

require "spec_helper"
require "metanorma/jis"
require "uniword"
require "tmpdir"

RSpec.describe Metanorma::Jis::Docx::Adapter do
  attr_reader :doc, :output_path

  before(:all) do
    @output_path = File.join(Dir.mktmpdir, "jis_all.docx")
    source = File.expand_path("../../../fixtures/jis_sample.xml", __dir__)
    described_class.new.convert(source, output_path)
    @doc = Uniword::DocumentFactory.from_file(output_path)
  end

  it "produces a valid .docx file", :aggregate_failures do
    expect(File.exist?(output_path)).to be(true)
    expect(File.size(output_path)).to be > 1000
  end

  it "opens via Uniword::DocumentFactory.from_file" do
    expect(doc).to be_a(Uniword::Wordprocessingml::DocumentRoot)
  end

  it "contains the JDT2026 body styles and Uniword's Word defaults" do
    path = Metanorma::Jis::Docx::StyleMapping.template_path(:body)
    template = Uniword.load(path).styles_configuration.styles.map(&:styleId)
    defaults = %w[DefaultParagraphFont NoList Normal TableNormal]
    expect(doc.styles_configuration.styles.map(&:styleId))
      .to match_array(template | defaults)
  end

  it "contains body paragraphs with cover content" do
    texts = doc.body.paragraphs.flat_map do |p|
      p.runs.flat_map { |r| Array(r.text).map(&:content) }
    end.compact
    expect(texts.join).to include("日本工業規格")
  end

  it "has headers from the template" do
    expect(doc.headers.size).to be > 0
  end

  it "has footers from the template" do
    expect(doc.footers.size).to be > 0
  end
end
