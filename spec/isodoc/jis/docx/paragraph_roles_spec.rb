# frozen_string_literal: true

require "spec_helper"
require "metanorma/jis"
require "tmpdir"
require "uniword"

# rubocop:disable-next RSpec/SpecFilePathFormat
RSpec.describe Metanorma::Jis::Docx::BodyRenderer, "#render" do
  let(:source) do
    <<~XML
      <jis-standard xmlns="https://www.metanorma.org/ns/jis" type="presentation">
        <sections><clause id="c">
          <p class="custom">Body</p>
          <p type="floating-title"><semx element="floating-title">Group <strong>A</strong></semx></p>
          <p type="noindent">Flush</p>
        </clause></sections>
      </jis-standard>
    XML
  end

  def document_for(template_path)
    doc = Uniword::Builder::DocumentBuilder.from_template(template_path)
    resolver = Metanorma::Jis::Docx::StyleResolver.new.for_template(doc.model)
    described_class.new(resolver)
      .render(Metanorma::Jis::Docx::Model::Root.from_xml(source), doc)
    saved_document(doc)
  end

  def saved_document(doc)
    Dir.mktmpdir do |dir|
      output = File.join(dir, "roles.docx")
      Uniword::DocumentWriter.new(doc.model).save(output)
      Uniword::DocumentFactory.from_file(output)
    end
  end

  def paragraph_styles(document)
    document.styles_configuration.styles.select(&:paragraph_style?)
      .to_h { |style| [style.styleId, style.name.val] }
  end

  def rendered_styles(template_path)
    document = document_for(template_path)
    styles = paragraph_styles(document)
    document.body.paragraphs.map do |paragraph|
      id = paragraph.style.value
      [paragraph.text, id, styles.fetch(id)]
    end
  end

  def expected_styles(body, noindent, heading)
    [
      ["Body", body, "段落"],
      ["Group A", heading, "くくり見出し"],
      ["Flush", noindent, "字下げなし段落"],
    ]
  end

  it "writes the bundled template's paragraph IDs" do
    expected = expected_styles("af5", "affffffff8", "aff5")
    path = Metanorma::Jis::Docx::StyleMapping.template_path
    expect(rendered_styles(path)).to eq(expected)
  end

  it "uses the JDT2026 commentary IDs when that template is selected" do
    path = File.join(Metanorma::Jis::Docx::StyleMapping::DATA_DIR,
                     "jdt2026/commentary.docx")
    expected = expected_styles("af", "affffffffffffffffe", "ae")
    expect(rendered_styles(path)).to eq(expected)
  end
end
