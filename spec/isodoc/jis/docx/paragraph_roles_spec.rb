# frozen_string_literal: true

require "spec_helper"
require "metanorma/jis"
require "tmpdir"
require "uniword"

# rubocop:disable-next RSpec/SpecFilePathFormat
RSpec.describe Metanorma::Jis::Docx::Adapter, "#convert" do
  let(:source) do
    <<~XML
      <jis-standard xmlns="https://www.metanorma.org/ns/jis" type="presentation">
        <sections><clause id="c">
          <p class="custom">Body</p>
          <ul><li><p type="noindent">Item</p></li></ul>
          <p type="floating-title"><semx element="floating-title">Group <strong>A</strong></semx></p>
          <p type="noindent">Flush</p>
        </clause></sections>
      </jis-standard>
    XML
  end

  def document_for(template_path)
    Dir.mktmpdir do |dir|
      output = File.join(dir, "roles.docx")
      described_class.new(template_path: template_path).convert(source, output)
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
      ["・ Item", noindent, "字下げなし段落"],
      ["Group A", heading, "くくり見出し"],
      ["Flush", noindent, "字下げなし段落"],
    ]
  end

  it "writes the bundled template's paragraph IDs in source order" do
    expected = expected_styles("af5", "affffffff8", "aff5")
    expect(rendered_styles(nil)).to eq(expected)
  end

  it "uses the JDT2026 commentary IDs when that template is selected" do
    path = File.join(Metanorma::Jis::Docx::StyleMapping::DATA_DIR,
                     "jdt2026/commentary.docx")
    expected = expected_styles("af", "affffffffffffffffe", "ae")
    expect(rendered_styles(path)).to eq(expected)
  end
end
