# frozen_string_literal: true

# Self-contained: avoids the gem spec_helper's heavier requires.
require "bundler/setup"
require "nokogiri"
require "metanorma/jis/document"
require "metanorma/jis/html"
require "metanorma/html/generator"

# The renderer registration contract: the JIS root and JIS annex must
# dispatch — an unregistered root renders reader chrome with no
# document body. (Real-fixture verification against mn-samples-jis
# JIS Z 5999 is documented in the PR: 116 paragraphs, 12 sections.)
RSpec.describe "Metanorma::Jis::Html::Renderer" do
  let(:xml) do
    <<~XML
      <metanorma xmlns="https://www.metanorma.org/ns/standoc" \
type="presentation" flavor="jis">
        <bibdata type="standard"><title>JIS Test</title></bibdata>
        <sections><clause id="_c1" obligation="normative">
          <title>Scope</title><p id="_p1">The scope.</p>
        </clause></sections>
      </metanorma>
    XML
  end

  it "renders the JIS root to a document body, not an empty shell" do
    model = Metanorma::Jis::Document::Root.from_xml(xml)
    html = Metanorma::Html::Generator.generate(model)
    page = Nokogiri::HTML(html)
    page.css("header, nav, .header-actions, button, kbd").remove

    expect(page.css("p").size).to be >= 1,
                                  "document body rendered no content (root dispatch missing)"
    expect(page.at("body").text).to include("The scope.")
  end

  it "is the renderer the flavor registry resolves" do
    entry = Metanorma::Core::Flavors.find(:jis)
    expect(entry.renderers[:html].call(nil)).to eq(Metanorma::Jis::Html::Renderer)
  end

  # JIS presentation XML writes its own middle title at the head of
  # <sections> (designation, number and the title in the document
  # language); it must reach the page instead of the English title.
  def middle_title_page(displayorder)
    order = displayorder ? %( displayorder="1") : ""
    xml = <<~XML
      <metanorma xmlns="https://www.metanorma.org/ns/standoc" \
type="presentation" flavor="jis">
        <bibdata type="standard">
          <title language="en" type="main">Invented widget rules</title>
          <title language="ja" type="main">発明の規則</title>
        </bibdata>
        <sections>
          <p class="zzSTDTitle1"#{order}>発明の規則</p>
          <clause id="_c1" obligation="normative" displayorder="2">
            <title>Scope</title><p id="_p1">The scope.</p>
          </clause>
        </sections>
      </metanorma>
    XML
    model = Metanorma::Jis::Document::Root.from_xml(xml)
    Nokogiri::HTML(Metanorma::Html::Generator.generate(model)).at_css("main").text
  end

  it "renders the displayed middle title paragraphs" do
    expect(middle_title_page(true)).to include("発明の規則")
  end

  it "keeps the bibdata title when the title paragraphs are not displayed" do
    expect(middle_title_page(false)).not_to include("発明の規則")
  end

  # The cover title is an h1 inside .main-section, whose heading colour is
  # the page ink: unreadable on the black cover without a rule of its own.
  it "colours the cover title like the rest of the cover" do
    model = Metanorma::Jis::Document::Root.from_xml(xml)
    css = Nokogiri::HTML(Metanorma::Html::Generator.generate(model))
      .css("style").text

    expect(css).to include("@media screen { .title-section .cover-title " \
                           "{ color: inherit; } }")
  end
end
