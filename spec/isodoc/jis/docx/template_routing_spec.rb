# frozen_string_literal: true

require "spec_helper"
require "metanorma/jis"
require "tmpdir"

RSpec.describe Metanorma::Jis::Docx::Adapter do
  let(:amendment) do
    File.read(File.expand_path("../../../fixtures/jis_amendment.xml", __dir__))
  end

  def selected_template(xml)
    adapter = described_class.new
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
end
