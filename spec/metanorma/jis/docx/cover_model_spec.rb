# frozen_string_literal: true

require "spec_helper"
require "metanorma/jis/docx/model"

# The spec sits next to model_spec.rb, not in a model/ folder of its own.
RSpec.describe Metanorma::Jis::Docx::Model::Cover do # rubocop:disable RSpec/SpecFilePathFormat
  def bibdata(doctype, relations = "")
    described_class.from_xml(<<~XML)
      <bibdata xmlns="https://www.metanorma.org/ns/jis">
        <ext><doctype>#{doctype}</doctype></ext>
        #{relations}
      </bibdata>
    XML
  end

  def adopted_from(docidentifier, description)
    <<~XML
      <relation type="adoptedFrom">
        <description>#{description}</description>
        <bibitem><docidentifier>#{docidentifier}</docidentifier></bibitem>
      </relation>
    XML
  end

  it "selects the primary JIS identifier among repeated identifiers" do
    cover = bibdata("japanese-industrial-standard", <<~XML)
      <docidentifier type="JIS">Z 1234</docidentifier>
      <docidentifier type="JIS" primary="true">Z 1234:2026</docidentifier>
    XML
    expect(cover.docidentifier).to eq("Z 1234:2026")
  end

  it "keeps an explicitly supplied document identifier" do
    cover = described_class.new(docidentifier: "Z 1234:2026")
    expect(cover.docidentifier).to eq("Z 1234:2026")
  end

  it "prefers a JIS identifier even without a primary flag" do
    cover = bibdata("japanese-industrial-standard", <<~XML)
      <docidentifier type="ISBN">978-4-542-00000-0</docidentifier>
      <docidentifier type="JIS">Z 1234:2026</docidentifier>
    XML
    expect(cover.docidentifier).to eq("Z 1234:2026")
  end

  it "reads identical adoption" do
    cover = bibdata("japanese-industrial-standard",
                    adopted_from("ISO 1234", "identical adopted from"))

    expect(cover).to have_attributes(intl_alignment: :idt,
                                     international_direction?: true,
                                     modified_adoption?: false)
  end

  it "reads modified adoption" do
    cover = bibdata("japanese-industrial-standard",
                    adopted_from("ISO 1234", "modified adopted from"))

    expect(cover).to have_attributes(intl_alignment: :mod,
                                     modified_adoption?: true)
  end

  it "reads international direction from an amendment's own relation" do
    cover = bibdata("amendment",
                    adopted_from("ISO 1234/Amd 1", "modified adopted from"))

    expect(cover).to have_attributes(amendment?: true,
                                     international_direction?: true)
  end

  it "recognizes an amendment without international direction" do
    expect(bibdata("amendment"))
      .to have_attributes(amendment?: true, intl_alignment: :none,
                          international_direction?: false)
  end

  {
    "a missing" => "",
    "an unknown" => "<description>non-equivalent adopted from</description>",
  }.each do |kind, description|
    it "leaves adoption degree unset for #{kind} description" do
      relation = %(<relation type="adoptedFrom">#{description}</relation>)

      expect(bibdata("amendment", relation))
        .to have_attributes(intl_alignment: nil, valid_alignment?: false,
                            international_direction?: true)
    end
  end

  it "ignores relations of other types" do
    description = "<description>modified adopted from</description>"
    relation = %(<relation type="updates">#{description}</relation>)

    expect(bibdata("amendment", relation))
      .to have_attributes(intl_alignment: :none,
                          international_direction?: false)
  end

  it "accepts explicit alignment when constructed directly" do
    expect(described_class.new(intl_alignment: :mod))
      .to have_attributes(modified_adoption?: true,
                          international_direction?: false)
  end
end
