# frozen_string_literal: true

require "tmpdir"
require "fileutils"
require "metanorma"
require "metanorma-jis"

RSpec.describe Metanorma::Jis::Document::Builder do
  HEADER = <<~ADOC
    = JIS model test
    :docnumber: 100
    :language: ja
    :doctype: japanese-industrial-standard
    :mn-document-class: jis
    :mn-output-extensions: xml
    :local-cache-only:
  ADOC

  def compile_model(adoc)
    Dir.mktmpdir("jis-model-spec") do |dir|
      source = File.join(dir, "document.adoc")
      File.write(source, adoc)
      out = File.join(dir, "out")
      FileUtils.mkdir_p(out)
      compiler = Metanorma::Compile.new
      compiler.compile(source, type: :jis, extension_keys: [:xml],
                               output_dir: out, agree_to_terms: true,
                               install_fonts: false, novalid: true,
                               base_dir: dir, frontend: :model)
      expect(compiler.errors).to eq([])
      File.read(File.join(out, "document.xml"), encoding: "UTF-8")
    end
  end

  it "builds a heading-declared terms section as terms and term entries" do
    xml = compile_model(HEADER + <<~ADOC)

      [[cls_1]]
      == 適用範囲

      Scope text.

      [heading=terms and definitions]
      == 用語及び定義

      === term one

      definition of term one
    ADOC

    expect(xml).to include("<terms ")
    expect(xml).to include("<term ")
    expect(xml).to include("term one")
  end

  it "keeps a Japanese-titled section whose title names no declared type as a clause" do
    xml = compile_model(HEADER + <<~ADOC)

      == 記号及び略語

      Body text.
    ADOC

    expect(xml).to include("<clause ")
    expect(xml).not_to include("<definitions")
  end
end
