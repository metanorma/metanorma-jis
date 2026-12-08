# frozen_string_literal: true

require "spec_helper"
require "isodoc/jis/docx/model"

RSpec.describe IsoDoc::Jis::Docx::Model::Cover do
  def bibdata(doctype, relations = "")
    described_class.from_xml(<<~XML)
      <bibdata xmlns="https://www.metanorma.org/ns/jis">
        <ext><doctype>#{doctype}</doctype></ext>
        #{relations}
      </bibdata>
    XML
  end

  it "reads identical adoption" do
    cover = bibdata("japanese-industrial-standard", <<~XML)
      <relation type="adoptedFrom">
        <description>identical adopted from</description>
        <bibitem><docidentifier>ISO 1234</docidentifier></bibitem>
      </relation>
    XML

    expect(cover.intl_alignment).to eq(:idt)
    expect(cover.international_direction?).to be(true)
    expect(cover.modified_adoption?).to be(false)
  end

  it "reads modified adoption" do
    cover = bibdata("japanese-industrial-standard", <<~XML)
      <relation type="adoptedFrom">
        <description>modified adopted from</description>
        <bibitem><docidentifier>ISO 1234</docidentifier></bibitem>
      </relation>
    XML

    expect(cover.intl_alignment).to eq(:mod)
    expect(cover.modified_adoption?).to be(true)
  end

  it "reads international direction from an amendment's own relation" do
    cover = bibdata("amendment", <<~XML)
      <relation type="adoptedFrom">
        <description>modified adopted from</description>
        <bibitem><docidentifier>ISO 1234/Amd 1</docidentifier></bibitem>
      </relation>
    XML

    expect(cover.amendment?).to be(true)
    expect(cover.international_direction?).to be(true)
  end

  it "recognizes an amendment without international direction" do
    cover = bibdata("amendment")

    expect(cover.amendment?).to be(true)
    expect(cover.international_direction?).to be(false)
    expect(cover.intl_alignment).to eq(:none)
  end

  ["", "<description>non-equivalent adopted from</description>"].each do |description|
    it "leaves adoption degree unset for #{description.empty? ? 'a missing' : 'an unknown'} description" do
      cover = bibdata("amendment", <<~XML)
        <relation type="adoptedFrom">#{description}</relation>
      XML

      expect(cover.intl_alignment).to be_nil
      expect(cover.valid_alignment?).to be(false)
      expect(cover.international_direction?).to be(true)
    end
  end

  it "ignores relations of other types" do
    cover = bibdata("amendment", <<~XML)
      <relation type="updates">
        <description>modified adopted from</description>
      </relation>
    XML

    expect(cover.intl_alignment).to eq(:none)
    expect(cover.international_direction?).to be(false)
  end

  it "accepts explicit alignment when constructed directly" do
    cover = described_class.new(intl_alignment: :mod)

    expect(cover.modified_adoption?).to be(true)
    expect(cover.international_direction?).to be(false)
  end
end
