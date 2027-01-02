# frozen_string_literal: true

require "spec_helper"
require "metanorma/jis"
require "uniword"
require "metanorma/document"
require "nokogiri"
require "tmpdir"
require "zip"

# This DOCX renderer lives under Metanorma::Jis in the IsoDoc spec tree.
# rubocop:disable-next RSpec/SpecFilePathFormat
RSpec.describe Metanorma::Jis::Docx::Renderers::ParagraphRenderer do
  let(:doc) { Uniword::Builder::DocumentBuilder.new }
  let(:resolver) { Metanorma::Jis::Docx::StyleResolver.new }
  let(:renderer) { described_class.new(doc: doc, resolver: resolver) }

  def rendered_paragraph(xml)
    node = Metanorma::Document::Components::Paragraphs::ParagraphBlock.from_xml(xml)
    renderer.render(node)
    doc.model.body.paragraphs.last
  end

  def rendered_style(xml)
    rendered_paragraph(xml).style
  end

  def saved_paragraph
    buffer = StringIO.new("".b)
    Uniword::DocumentWriter.new(doc.model).write_to_stream(buffer)
    Zip::File.open_buffer(buffer.string) do |zip|
      xml = Nokogiri::XML(zip.read("word/document.xml"))
      return xml.at_xpath("//w:body/w:p")
    end
  end

  it "uses 字下げなし段落 for Standoc's noindent role" do
    expect(rendered_style('<p type="noindent">Text</p>'))
      .to eq(resolver.paragraph_style(:body_text_noindent))
  end

  it "uses くくり見出し for a group heading" do
    expect(rendered_style('<p type="group-heading">Title</p>'))
      .to eq(resolver.paragraph_style(:group_heading))
  end

  it "uses レイアウト調整用 for a layout spacer" do
    expect(rendered_style('<p class="spacer"/>'))
      .to eq(resolver.paragraph_style(:layout_spacer))
  end

  context "with the adapter's JIS template" do
    let(:spacer) { '<p class="spacer"/>' }
    let(:xml) do
      <<~XML
        <jis-standard xmlns="https://www.metanorma.org/ns/jis" type="presentation">
          <sections><clause><p>Before</p>#{spacer}<p>After</p></clause></sections>
        </jis-standard>
      XML
    end

    def saved_parts
      Dir.mktmpdir do |dir|
        path = File.join(dir, "spacer.docx")
        Metanorma::Jis::Docx::Adapter.new.convert(xml, path)
        Zip::File.open(path) do |zip|
          %w[document styles].map { |part| Nokogiri::XML(zip.read("word/#{part}.xml")) }
        end
      end
    end

    def paragraph_style_name(paragraph, styles)
      id = paragraph.at_xpath("w:pPr/w:pStyle/@w:val").value
      styles.at_xpath(
        "//w:style[@w:type='paragraph'][@w:styleId='#{id}']/w:name/@w:val",
      ).value
    end

    it "writes the protected line in レイアウト調整用", :aggregate_failures do
      document, styles = saved_parts
      paragraphs = document.xpath("//w:body/w:p")
      expect(paragraphs.map(&:text)).to eq(["Before", "\u00A0", "After"])
      expect(paragraph_style_name(paragraphs[1], styles)).to eq("レイアウト調整用")
    end

    context "with strong text in the spacer" do
      let(:spacer) { '<p type="layout-spacer"><strong>Title</strong></p>' }

      def character_style_name(properties, styles)
        id = properties.at_xpath("w:rStyle/@w:val").value
        styles.at_xpath(
          "//w:style[@w:type='character'][@w:styleId='#{id}']/w:name/@w:val",
        ).value
      end

      it "saves 強調 without direct bold", :aggregate_failures do
        document, styles = saved_parts
        properties = document.at_xpath("//w:r[w:t='Title']/w:rPr")
        expect(character_style_name(properties, styles)).to eq("強調")
        expect(properties.xpath("w:b")).to be_empty
      end
    end
  end

  it "keeps a protected layout spacer between body paragraphs" do
    rendered_paragraph("<p>Before</p>")
    rendered_paragraph('<p type="layout-spacer"/>')
    rendered_paragraph("<p>After</p>")

    expect(doc.model.body.paragraphs.map(&:text))
      .to eq(["Before", "\u00A0", "After"])
  end

  it "leaves an ordinary empty body paragraph empty" do
    expect(rendered_paragraph("<p/>")).to have_attributes(
      style: eq(resolver.paragraph_style(:body_text)), runs: be_empty,
    )
  end

  it "keeps author text in a paragraph with the spacer class" do
    paragraph = rendered_paragraph('<p class="spacer">Real text</p>')
    expect(paragraph.text).to eq("Real text")
  end

  it "keeps inline-only content and its formatting in a layout spacer" do
    xml = '<p type="layout-spacer"><strong>Title</strong></p>'
    runs = rendered_paragraph(xml).runs
    expect(runs.map { |run| [run.text_string, run.properties.style.value] })
      .to eq([["Title", resolver.lookup(:emphasis)]])
  end

  it "preserves a point bookmark in a spacer" do
    xml = '<p type="spacer"><bookmark id="target"/></p>'
    paragraph = rendered_paragraph(xml)
    expect(paragraph.bookmark_starts.map(&:name)).to eq(["target"])
  end

  it "protects a whitespace-only spacer" do
    expect(rendered_paragraph('<p type="spacer">　 </p>').text).to eq("\u00A0")
  end

  ["<br/>", "<tab/>", "<index/>", "<em/>", '<xref target="a"/>',
   "<stem/>"].each do |element|
    it "protects a spacer containing only #{element}" do
      paragraph = rendered_paragraph(%(<p type="spacer">#{element}</p>))
      expect(paragraph.text).to eq("\u00A0")
    end
  end

  it "protects an anchor-only spacer while keeping its bookmark" do
    xml = '<p class="spacer"><bookmark id="b1" anchor="anchorx"/></p>'
    expect(rendered_paragraph(xml)).to have_attributes(
      text: "\u00A0", bookmark_starts: [have_attributes(name: "b1")],
    )
  end

  it "writes a point bookmark between the surrounding text runs" do
    rendered_paragraph('<p>x<bookmark id="mid"/>y</p>')
    children = saved_paragraph.element_children.reject { |e| e.name == "pPr" }
    expect(children.map { |e| [e.name, e.text] }).to eq(
      [["r", "x"], ["bookmarkStart", ""], ["bookmarkEnd", ""], ["r", "y"]],
    )
  end

  it "keeps source newlines as literal text", :aggregate_failures do
    rendered_paragraph("<p>first line\nsecond line</p>")
    paragraph = saved_paragraph
    expect(paragraph.xpath(".//w:br")).to be_empty
    expect(paragraph.xpath(".//w:t").text).to eq("first line\nsecond line")
  end

  it "keeps a point bookmark between equally formatted runs" do
    rendered_paragraph('<p><em>x</em><bookmark id="mid"/><em>y</em></p>')
    path = "w:r[w:rPr/w:i] | w:bookmarkStart | w:bookmarkEnd"
    expect(saved_paragraph.xpath(path).map { |e| [e.name, e.text] }).to eq(
      [["r", "x"], ["bookmarkStart", ""], ["bookmarkEnd", ""], ["r", "y"]],
    )
  end

  it "recognizes the no-indent role in the paragraph class" do
    expect(rendered_style('<p class="no-indent">Text</p>'))
      .to eq(resolver.paragraph_style(:body_text_noindent))
  end

  it "uses body text for a plain paragraph" do
    expect(rendered_style("<p>Text</p>"))
      .to eq(resolver.paragraph_style(:body_text))
  end

  it "falls back to body text for an unknown class" do
    expect(rendered_style('<p class="custom">Text</p>'))
      .to eq(resolver.paragraph_style(:body_text))
  end

  def rendered_text(content)
    rendered_style(<<~XML.strip)
      <p type="floating-title"><semx element="floating-title">#{content}</semx></p>
    XML
    doc.model.body.paragraphs.first.text
  end

  def links
    <<~XML.delete("\n")
      <link id="l" target="a">See details</link>
      <semx element="link" source="l"><fmt-link target="a">
      <span>See <em>details</em></span></fmt-link></semx> or <link target="b">more</link>
    XML
  end

  def references_and_math
    <<~XML.delete("\n")
      <xref id="x" target="s">source</xref>
      <semx source="x"><fmt-xref target="s"><span>Clause 1</span></fmt-xref></semx>
       <semx><fmt-eref><span>JIS <strong>X</strong></span></fmt-eref></semx>
       <stem id="m"><asciimath>x</asciimath></stem>
      <fmt-stem><semx source="m"><math xmlns="http://www.w3.org/1998/Math/MathML">
      <mi>x</mi><mo>&lt;</mo><mi>y</mi></math></semx></fmt-stem>
    XML
  end

  it "renders a link's presentation label once and keeps unpaired links" do
    expect(rendered_text(links)).to eq("See details or more")
  end

  it "keeps nested text in formatted references and math" do
    expect(rendered_text(references_and_math)).to eq("Clause 1 JIS X x<y")
  end
end
