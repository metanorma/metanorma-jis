# frozen_string_literal: true

require "spec_helper"
require "metanorma/jis"

# rubocop:disable-next RSpec/SpecFilePathFormat
RSpec.describe Metanorma::Jis::Docx::TemplateRouter do
  let(:modified_adoption) do
    { type: "adoptedFrom", description: "modified adopted from" }
  end

  def route(doctype, **facts)
    cover = Metanorma::Jis::Docx::Model::Cover.new(doctype: doctype, **facts)
    described_class.route(cover)
  end

  def layout(key)
    path = File.expand_path("../../../../data/jis/jdt2026/#{key}.docx", __dir__)
    expect(File.file?(path)).to be(true), "Missing layout #{path}"
    path
  end

  {
    "japanese-industrial-standard" => "cover-jis",
    "technical-report" => "cover-tr",
    "technical-specification" => "cover-ts",
  }.each do |doctype, key|
    it "selects the #{doctype} cover, body and companions" do
      expect(route(doctype)).to have_attributes(
        cover: layout(key),
        body: layout("body"),
        companions: [layout("commentary"), layout("index")],
      )
    end
  end

  it "uses the MOD body for modified adoption" do
    paths = route("japanese-industrial-standard", intl_alignment: :mod)
    expect(paths.body).to eq(layout("body-mod"))
  end

  it "keeps the regular body for identical adoption" do
    paths = route("japanese-industrial-standard", intl_alignment: :idt)
    expect(paths.body).to eq(layout("body"))
  end

  {
    "amendment" => "body-amd",
    "technical-corrigendum" => "body-amd-intl",
  }.each do |doctype, international_body|
    it "uses the #{doctype} body with international direction even for MOD" do
      expect(route(doctype, relations: [modified_adoption])).to have_attributes(
        cover: layout("cover-amd"),
        body: layout(international_body),
        companions: [],
      )
    end

    it "uses the #{doctype} body without international direction" do
      expect(route(doctype)).to have_attributes(
        cover: layout("cover-amd"),
        body: layout("body-amd-no-intl"),
        companions: [],
      )
    end
  end

  it "recognizes international direction without a known adoption degree" do
    paths = route("amendment", relations: [{ type: "adoptedFrom" }])
    expect(paths.body).to eq(layout("body-amd"))
  end

  it "rejects an unconfigured doctype" do
    expect { route("unknown") }
      .to raise_error(Metanorma::Jis::Docx::Errors::UnknownDoctypeError)
  end

  it "resolves the default amendment layout" do
    mapping = Metanorma::Jis::Docx::StyleMapping
    expect(mapping.template_path(:"body-amd")).to eq(layout("body-amd"))
  end
end
