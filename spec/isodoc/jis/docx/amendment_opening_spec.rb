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
    front_end = paragraphs.rindex { |p| p.properties&.section_properties }
    paragraphs.drop(front_end + 1).first(4)
  end

  let(:expected_opening) do
    [
      ["追補1の序文", "序文"],
      ["X 0001:2020を，次のように改正する。", "段落"],
      ["", "罫線段落"],
      ["（以下，改正内容）", "段落"],
    ]
  end

  let(:amendment) { File.read(fixture("jis_amendment.xml")) }
  let(:document) { document_for(amendment) }
  let(:opening) { body_opening(document) }
  let(:styles) do
    document.styles_configuration.styles.to_h { |s| [s.styleId, s] }
  end

  shared_examples "the amendment opening" do
    it "opens the amendment body with the four JDT paragraphs in order" do
      paragraphs = opening.map do |paragraph|
        [paragraph.text, styles.fetch(paragraph.style.value).name.val]
      end
      expect(paragraphs).to eq(expected_opening)
    end
  end

  context "with body-amd-no-intl" do
    it_behaves_like "the amendment opening"
  end

  context "with body-amd" do
    let(:document) do
      adoption = <<~XML
        <relation type="adoptedFrom">
          <description>modified adopted from</description>
          <bibitem><docidentifier>ISO 1234/Amd 1</docidentifier></bibitem>
        </relation>
      XML
      document_for(amendment.sub("</bibdata>", "#{adoption}</bibdata>"))
    end

    it_behaves_like "the amendment opening"
  end

  it "uses the saved document's 段落 style for the statement and marker" do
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

  # The JDT2019 sample also uses 序文 for its scope heading. Compare style
  # names, since styleIds are local to the routed body template.
  it "opens an ordinary standard with Scope and no amendment preamble" do
    sample = document_for(fixture("jis_sample.xml"))
    expect(named_opening(sample))
      .to eq([["Scope", "序文"], ["This is a JIS sample document.", "段落"]])
  end

  def named_opening(document)
    names = document.styles_configuration.styles.to_h do |s|
      [s.styleId, s.name.val]
    end
    body_opening(document).map { |p| [p.text, names.fetch(p.style.value)] }
  end
end
