# frozen_string_literal: true

require "spec_helper"
require "metanorma/jis/docx/model"

RSpec.describe Metanorma::Jis::Docx::Model do
  describe "Root" do
    it "is a lutaml-model Serializable" do
      expect(described_class::Root.ancestors)
        .to include(Lutaml::Model::Serializable)
    end

    it "declares JIS-specific section attributes" do
      attrs = described_class::Root.attributes.keys.map(&:to_s)
      expect(attrs).to include("cover", "commentary", "index")
    end
  end

  describe "Cover" do
    it "accepts the JIS doctypes" do
      expect(described_class::Cover::JIS_DOCTYPES)
        .to include("japanese-industrial-standard", "technical-report",
                    "technical-specification", "amendment")
    end

    it "recognizes international alignment markers" do
      expect(described_class::Cover::INTERNATIONAL_ALIGNMENT)
        .to eq(%i[idt mod neq none])
    end

    describe "#dual_language?" do
      it "is true when both ja and en titles are present" do
        cover = described_class::Cover.new(title_ja: "日本語", title_en: "English")
        expect(cover.dual_language?).to be(true)
      end

      it "is false when only ja title is present" do
        cover = described_class::Cover.new(title_ja: "日本語")
        expect(cover.dual_language?).to be(false)
      end
    end

    describe "#amendment?" do
      it "is true for amendment doctype" do
        cover = described_class::Cover.new(doctype: "amendment")
        expect(cover.amendment?).to be(true)
      end

      it "is true for technical-corrigendum doctype" do
        cover = described_class::Cover.new(doctype: "technical-corrigendum")
        expect(cover.amendment?).to be(true)
      end

      it "is false for japanese-industrial-standard" do
        cover = described_class::Cover.new(doctype: "japanese-industrial-standard")
        expect(cover.amendment?).to be(false)
      end
    end
  end

  describe "doctype XML mapping" do
    let(:cover) do
      xml = <<~XML
        <bibdata xmlns="https://www.metanorma.org/ns/jis">
          <ext>
            <doctype language="ja">追補</doctype>
            <doctype#{language_attribute}>technical-report</doctype>
            <doctype#{language_attribute}>amendment</doctype>
          </ext>
        </bibdata>
      XML
      described_class::Cover.from_xml(xml)
    end

    context "with no language attribute" do
      let(:language_attribute) { "" }

      it "prefers the first unlocalized doctype" do
        expect(cover.doctype).to eq("technical-report")
      end
    end

    context "with an empty language attribute" do
      let(:language_attribute) { ' language=""' }

      it "prefers the first unlocalized doctype" do
        expect(cover.doctype).to eq("technical-report")
      end
    end

    context "when every doctype has a language" do
      let(:language_attribute) { ' language="en"' }

      it "falls back to the first doctype" do
        expect(cover.doctype).to eq("追補")
      end
    end
  end

  describe "amendment fixture" do
    let(:fixture) do
      File.read(File.expand_path("../../../fixtures/jis_amendment.xml",
                                 __dir__))
    end

    it "parses into a Root whose cover is an amendment", :aggregate_failures do
      root = described_class::Root.from_xml(fixture)
      expect(root.cover.doctype).to eq("amendment")
      expect(root.cover.amendment?).to be(true)
    end
  end

  describe "amendment metadata" do
    let(:cover) do
      xml = File.read(File.expand_path("../../../fixtures/jis_amendment.xml",
                                       __dir__))
      described_class::Root.from_xml(xml).cover
    end

    it "reads the base standard identifier without the JIS prefix" do
      expect(cover.parent_docidentifier).to eq("X 0001:2020")
    end

    it "reads the amendment number from the structured identifier" do
      expect(cover.amendment_number).to eq("1")
    end

    it "ignores relations that do not update a standard" do
      xml = <<~XML
        <bibdata xmlns="https://www.metanorma.org/ns/jis">
          <relation type="adoptedFrom">
            <bibitem><docidentifier>ISO 123:2024</docidentifier></bibitem>
          </relation>
          <relation type="updates">
            <bibitem><docidentifier>X 0002:2021</docidentifier></bibitem>
          </relation>
        </bibdata>
      XML
      expect(described_class::Cover.from_xml(xml).parent_docidentifier)
        .to eq("X 0002:2021")
    end

    it "prefers the JIS identifier when the updated standard has several identifiers" do
      xml = <<~XML
        <bibdata xmlns="https://www.metanorma.org/ns/jis">
          <relation type="updates">
            <bibitem>
              <docidentifier type="ISO">ISO 1</docidentifier>
              <docidentifier type="JIS">JIS X 0001:2020</docidentifier>
            </bibitem>
          </relation>
        </bibdata>
      XML
      expect(described_class::Cover.from_xml(xml).parent_docidentifier)
        .to eq("X 0001:2020")
    end

    it "keeps explicitly supplied metadata" do
      explicit = described_class::Cover.new(
        parent_docidentifier: "X 0003:2022", amendment_number: "2",
        intl_alignment: :mod
      )
      expect([explicit.parent_docidentifier, explicit.amendment_number,
              explicit.intl_alignment]).to eq(["X 0003:2022", "2", :mod])
    end
  end

  describe "modified adoption golden fixture" do
    let(:root) do
      path = File.expand_path("../../../fixtures/jis_modified.xml", __dir__)
      described_class::Root.from_xml(File.read(path))
    end

    it "places the purpose clause inside the commentary" do
      clause = root.commentary.first.clause.first
      expect(clause.title.text).to eq(["制定の趣旨"])
    end

    it "supplies both kana and Latin index entries" do
      expect(root.index).to have_attributes(kana_index: ["あつりょく"],
                                            latin_index: ["Atmosphere"])
    end

    it "selects MOD adoption with a comparison annex", :aggregate_failures do
      expect(root.cover).to be_modified_adoption
      expect(root.annex.first.title.text).to eq(["JISと対応国際規格との対比表"])
      expect(root.annex.first.tables).not_to be_empty
    end
  end

  describe "sample fixture" do
    let(:cover) do
      xml = File.read(File.expand_path("../../../fixtures/jis_sample.xml",
                                       __dir__))
      described_class::Root.from_xml(xml).cover
    end

    it "reads the standard doctype from bibdata/ext" do
      expect(cover.doctype).to eq("japanese-industrial-standard")
    end

    it "has no amendment metadata" do
      expect([cover.parent_docidentifier, cover.amendment_number])
        .to eq([nil, nil])
    end

    it "does not identify the standard as an amendment" do
      expect(cover.amendment?).to be(false)
    end
  end

  describe "Sections" do
    it "dispatches JisClauseSection as subclass of IsoClauseSection" do
      expect(described_class::Sections::JisClauseSection.ancestors)
        .to include(Metanorma::IsoDocument::Sections::IsoClauseSection)
    end

    it "marks JisAnnexSection with a commentary attribute" do
      expect(described_class::Sections::JisAnnexSection.attributes.keys)
        .to include(:commentary)
    end

    it "models JisCommentarySection as an AnnexSection subclass" do
      expect(described_class::Sections::JisCommentarySection.ancestors)
        .to include(Metanorma::StandardDocument::Sections::AnnexSection)
    end

    it "models JisIndexSection with dual-alphabet collections" do
      attrs = described_class::Sections::JisIndexSection.attributes.keys
      expect(attrs).to include(:kana_index, :latin_index)
    end
  end

  describe "Terms" do
    it "models JisTerm as a subclass of IsoTerm" do
      expect(described_class::Terms::JisTerm.ancestors)
        .to include(Metanorma::IsoDocument::Terms::IsoTerm)
    end
  end

  describe "Namespace" do
    it "uses the JIS namespace URI" do
      expect(described_class::Namespace.uri.to_s)
        .to eq("https://www.metanorma.org/ns/jis")
    end
  end
end
