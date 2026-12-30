# frozen_string_literal: true

require "spec_helper"
require "metanorma/jis"
require "tmpdir"
require "uniword"

# rubocop:disable-next RSpec/SpecFilePathFormat
RSpec.describe Metanorma::Jis::Docx::Adapter do
  def fixture(name)
    File.expand_path("../../../fixtures/#{name}", __dir__)
  end

  def document_for(source)
    Dir.mktmpdir do |dir|
      output = File.join(dir, "jis.docx")
      described_class.new.convert(source, output)
      Uniword::DocumentFactory.from_file(output)
    end
  end

  def body_opening(document)
    paragraphs = document.body.paragraphs
    page_break = paragraphs.index do |paragraph|
      paragraph.runs.any? do |run|
        Array(run.break).any? { |br| br.type == "page" }
      end
    end
    paragraphs.drop(page_break + 1).first(4)
  end

  let(:expected_opening) do
    [
      ["追補1の序文", "affffffffa"],
      ["X 0001:2020を，次のように改正する。", "af5"],
      ["", "af6"],
      ["（以下，改正内容）", "af5"],
    ]
  end

  let(:document) { document_for(fixture("jis_amendment.xml")) }
  let(:opening) { body_opening(document) }

  it "opens the amendment body with the four JDT paragraphs in order" do
    expect(opening.map { |p| [p.text, p.style.value] }).to eq(expected_opening)
  end

  it "uses the saved document's 段落 style for the statement and marker" do
    styles = document.styles_configuration.styles.to_h { |s| [s.styleId, s] }
    names = opening.values_at(1, 3).map do |paragraph|
      styles.fetch(paragraph.style.value).name.val
    end
    expect(names).to eq(%w[段落 段落])
  end

  def amendment_source
    <<~ADOC
      = Document title
      Author
      :docfile: test.adoc
      :nodoc:
      :novalid:
      :no-isobib:
      :doctype: amendment
      :docnumber: 1000
      :partnumber: 1
      :amendment-number: 3
      :updates: JIS Z 1000-1:1980
    ADOC
  end

  it "names the standard supplied by the AsciiDoc updates attribute" do
    semantic = Asciidoctor.convert(amendment_source, *OPTIONS)
    presentation = IsoDoc::Jis::PresentationXMLConvert.new(presxml_options)
      .convert("test", semantic, true)
    statement = body_opening(document_for(presentation))[1]
    expect(statement.text).to eq("Z 1000-1:1980を，次のように改正する。")
  end

  # The JDT2019 sample also uses 序文 for its scope heading.
  it "opens an ordinary standard with Scope and no amendment preamble" do
    sample = body_opening(document_for(fixture("jis_sample.xml")))
    expected = [["Scope", "affffffffa"],
                ["This is a JIS sample document.", "af5"]]
    expect(sample.map { |p| [p.text, p.style.value] }).to eq(expected)
  end
end
