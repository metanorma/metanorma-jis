# frozen_string_literal: true

require "spec_helper"
require "tmpdir"
require "uniword"

# rubocop:disable-next RSpec/SpecFilePathFormat
RSpec.describe Metanorma::Jis::Docx::Renderers::ReferencesRenderer do
  let(:xml) do
    <<~XML
      <jis-standard xmlns="https://www.metanorma.org/ns/jis" type="presentation">
        <sections>
          <references normative="true">
            <bibitem><docidentifier>JIS Z 8301</docidentifier><title>規格票の様式</title></bibitem>
          </references>
        </sections>
        <bibliography>
          <references normative="false">
            <bibitem><docidentifier>ISO 9000</docidentifier><title>用語</title></bibitem>
          </references>
        </bibliography>
      </jis-standard>
    XML
  end

  let(:paragraphs) do
    Dir.mktmpdir do |dir|
      path = File.join(dir, "references.docx")
      Metanorma::Jis::Docx::Adapter.new(template: :body).convert(xml, path)
      Uniword::DocumentFactory.from_file(path).body.paragraphs
    end
  end

  def entry_runs(identifier)
    entry = paragraphs.find { |para| para.text.start_with?(identifier) }
    entry.runs.map do |run|
      [run.text_string, run.properties&.style&.value]
    end
  end

  it "uses 引用規格番号 and 強調 only on the respective standard numbers",
     :aggregate_failures do
    expect(entry_runs("JIS Z 8301"))
      .to eq([["JIS Z 8301", "afffd"], ["　", nil], ["規格票の様式", nil]])
    expect(entry_runs("ISO 9000"))
      .to eq([["ISO 9000", "afffff2"], ["　", nil], ["用語", nil]])
  end
end
