# frozen_string_literal: true

require "spec_helper"
require "metanorma/jis"
require "tmpdir"

RSpec.describe Metanorma::Jis::Docx::Adapter do
  let(:amendment) do
    File.read(File.expand_path("../../../fixtures/jis_amendment.xml", __dir__))
  end

  def selected_template(xml, **options)
    adapter = described_class.new(**options)
    Dir.mktmpdir do |dir|
      adapter.convert(xml, File.join(dir, "output.docx"))
    end
    adapter.template_path
  end

  it "uses body-amd for an amendment with international direction" do
    adoption = <<~XML
      <relation type="adoptedFrom">
        <description>modified adopted from</description>
        <bibitem><docidentifier>ISO 1234/Amd 1</docidentifier></bibitem>
      </relation>
    XML
    xml = amendment.sub("</bibdata>", "#{adoption}</bibdata>")
    expect(selected_template(xml)).to eq(
      Metanorma::Jis::Docx::StyleMapping.template_path(:"body-amd")
    )
  end

  it "uses body-amd-no-intl for the amendment fixture with only an updates relation" do
    expect(selected_template(amendment)).to eq(
      Metanorma::Jis::Docx::StyleMapping.template_path(:"body-amd-no-intl")
    )
  end

  it "honours an explicit template key for an amendment" do
    expect(selected_template(amendment, template: :"body-mod")).to eq(
      Metanorma::Jis::Docx::StyleMapping.template_path(:"body-mod")
    )
  end

  it "honours an explicit template path for an amendment" do
    path = Metanorma::Jis::Docx::StyleMapping.template_path
    expect(selected_template(amendment, template_path: path)).to eq(path)
  end

  it "reloads the JIS template when a standard follows an amendment" do
    adapter = described_class.new
    sample = File.expand_path("../../../fixtures/jis_sample.xml", __dir__)
    Dir.mktmpdir do |dir|
      adapter.convert(amendment, File.join(dir, "amendment.docx"))
      output = File.join(dir, "standard.docx")
      adapter.convert(sample, output)
      document = Uniword::DocumentFactory.from_file(output)
      expect(document.styles_configuration.styles.size).to be > 600
    end
  end
end
