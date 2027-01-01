# frozen_string_literal: true

require "spec_helper"
require "tmpdir"
require "uniword"

# rubocop:disable-next RSpec/SpecFilePathFormat
RSpec.describe Metanorma::Jis::Docx::Renderers::ReferencesRenderer do
  let(:xml) do
    <<~XML
      <jis-standard xmlns="https://www.metanorma.org/ns/jis" type="presentation">
        <bibdata><language>en</language></bibdata>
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
            <bibitem>
              <docidentifier>IEEE 802<sup>TM</sup> x</docidentifier>
              <title>T</title>
            </bibitem>
            <bibitem>
              <docidentifier>JIS Z 8302</docidentifier>
              <formattedref><em>Rules for the layout of standards</em></formattedref>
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
            <bibitem>
              <docidentifier>ISO 1234</docidentifier>
              <title type="main" language="fr">Principal</title>
              <title type="title-main" language="en">Main</title>
              <title type="main" language="en">Main</title>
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
    runs(entry)
  end

  def runs(entry)
    entry.runs.map do |run|
      [run.text_string, run.properties&.style&.value]
    end
  end

  context "with a bibliography and no body clauses" do
    let(:xml) do
      <<~XML
        <jis-standard xmlns="https://www.metanorma.org/ns/jis" type="presentation">
          <bibliography>
            <references normative="false">
              <bibitem>
                <docidentifier type="metanorma-ordinal">[1]</docidentifier>
                <formattedref>Smith, J. <em>A book</em>. 2001.</formattedref>
              </bibitem>
            </references>
          </bibliography>
          <commentary><title>解説</title></commentary>
          <index><kana-index>あ</kana-index></index>
        </jis-standard>
      XML
    end

    it "writes an ordinal-only entry as one plain run without a separator" do
      entry = paragraphs.find { |para| para.text.include?("Smith") }
      expect(runs(entry)).to eq([["Smith, J. A book. 2001.", nil]])
    end

    it "keeps the bibliography in the body before commentary and index" do
      order = paragraphs.map do |para|
        para.properties&.section_properties ? :break : para.text.strip
      end
      expect(order).to eq(["引用規格", "Smith, J. A book. 2001.", :break, "解説",
                           :break, "用語索引", "用語索引（五十音順）", :break, "あ"])
    end
  end

  it "uses the formatted reference for a hand-written entry without a title" do
    expect(entry_runs("JIS Z 8302").last)
      .to eq(["Rules for the layout of standards", nil])
  end

  it "keeps inline identifier text in order in one styled run" do
    expect(entry_runs("IEEE 802"))
      .to eq([["IEEE 802TM x", "afffd"], ["　", nil], ["T", nil]])
  end

  it "selects one main title in the document language" do
    expect(entry_runs("ISO 1234").last).to eq(["Main", nil])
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
