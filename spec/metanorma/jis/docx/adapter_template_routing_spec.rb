# frozen_string_literal: true

require "spec_helper"
require "metanorma/jis"
require "tmpdir"

RSpec.describe Metanorma::Jis::Docx::Adapter do
  let(:amendment) do
    File.read(File.expand_path("../../../fixtures/jis_amendment.xml", __dir__))
  end

  let(:international_amendment) do
    adoption = <<~XML
      <relation type="adoptedFrom">
        <description>modified adopted from</description>
        <bibitem><docidentifier>ISO 1234/Amd 1</docidentifier></bibitem>
      </relation>
    XML
    amendment.sub("</bibdata>", "#{adoption}</bibdata>")
  end

  def selected_template(xml, **options)
    adapter = described_class.new(**options)
    Dir.mktmpdir do |dir|
      adapter.convert(xml, File.join(dir, "output.docx"))
    end
    adapter.template_path
  end

  def template_path(key = :jis)
    Metanorma::Jis::Docx::StyleMapping.template_path(key)
  end

  it "uses body-amd for an amendment with international direction" do
    expect(selected_template(international_amendment))
      .to eq(template_path(:"body-amd"))
  end

  it "uses body-amd-no-intl for an amendment with only an updates relation" do
    expect(selected_template(amendment))
      .to eq(template_path(:"body-amd-no-intl"))
  end

  it "honours an explicit template key for an amendment" do
    expect(selected_template(amendment, template: :"body-mod"))
      .to eq(template_path(:"body-mod"))
  end

  it "honours an explicit template path for an amendment" do
    path = template_path
    expect(selected_template(amendment, template_path: path)).to eq(path)
  end

  def standard_after_amendment
    adapter = described_class.new
    sample = File.expand_path("../../../fixtures/jis_sample.xml", __dir__)
    Dir.mktmpdir do |dir|
      adapter.convert(international_amendment, File.join(dir, "amendment.docx"))
      output = File.join(dir, "standard.docx")
      adapter.convert(sample, output)
      Uniword::DocumentFactory.from_file(output)
    end
  end

  def style_ids(document)
    document.styles_configuration.styles.map(&:styleId)
  end

  # body-amd has styles that body lacks, so a stale template would show.
  it "reloads the JIS template when a standard follows an amendment" do
    defaults = %w[DefaultParagraphFont NoList Normal TableNormal]
    expected = style_ids(Uniword.load(template_path(:body))) | defaults
    expect(style_ids(standard_after_amendment)).to match_array(expected)
  end
end
