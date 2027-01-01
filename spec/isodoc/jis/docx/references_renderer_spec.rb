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
            <bibitem>
              <docidentifier type="JIS">JIS Z 8301</docidentifier>
              <docidentifier scope="biblio-tag">JIS Z 8301</docidentifier>
              <title>規格票の様式</title>
            </bibitem>
            <bibitem hidden="true">
              <docidentifier>JIS X 0001</docidentifier>
              <title>非表示の項目</title>
            </bibitem>
          </references>
        </sections>
        <bibliography>
          <references normative="false">
            <bibitem>
              <docidentifier scope="biblio-tag">[1] ISO 9000</docidentifier>
              <docidentifier type="ISO">ISO 9000</docidentifier>
              <title>用語</title>
            </bibitem>
            <bibitem>
              <docidentifier type="metanorma-ordinal">[4]</docidentifier>
              <docidentifier type="ISO">ISO 14001</docidentifier>
              <title>環境管理</title>
            </bibitem>
          </references>
          <references normative="false" hidden="true">
            <bibitem>
              <docidentifier>ISO 9001</docidentifier>
              <title>非表示の節</title>
            </bibitem>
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

  it "omits hidden items and entire hidden sections", :aggregate_failures do
    texts = paragraphs.map(&:text)
    expect(texts.count("引用規格")).to eq(2)
    expect(texts.join).not_to match(/JIS X 0001|ISO 9001|非表示/)
  end

  it "skips a leading ordinal when no identifier is marked primary" do
    expect(entry_runs("ISO 14001"))
      .to eq([["ISO 14001", "afffff2"], ["　", nil], ["環境管理", nil]])
  end

  it "styles each standard number once even with a biblio-tag identifier",
     :aggregate_failures do
    expect(entry_runs("JIS Z 8301"))
      .to eq([["JIS Z 8301", "afffd"], ["　", nil], ["規格票の様式", nil]])
    expect(entry_runs("ISO 9000"))
      .to eq([["ISO 9000", "afffff2"], ["　", nil], ["用語", nil]])
  end
end
