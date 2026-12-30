# frozen_string_literal: true

require "spec_helper"
require "tmpdir"
require "uniword"

RSpec.describe "JIS DOCX preface", type: :feature do
  let(:xml) do
    <<~XML
      <jis-standard xmlns="https://www.metanorma.org/ns/jis" type="presentation">
        <boilerplate>
          <copyright-statement><clause><p>原案作成者</p></clause></copyright-statement>
          <feedback-statement><p>この規格への意見</p></feedback-statement>
        </boilerplate>
        <preface>
          <foreword>
            <title>Foreword</title>
            <fmt-title><semx element="title">まえがき</semx></fmt-title>
            <p>この規格は，<strong>産業標準化法</strong>に基づきます。</p>
            <p>改正の経緯</p>
          </foreword>
          <clause type="toc"><fmt-title>目　次</fmt-title></clause>
        </preface>
        <sections><clause><title>1 適用範囲</title><p>本文</p></clause></sections>
      </jis-standard>
    XML
  end

  let(:document) do
    Dir.mktmpdir do |dir|
      path = File.join(dir, "preface.docx")
      Metanorma::Jis::Docx::Adapter.new.convert(xml, path)
      Uniword::DocumentFactory.from_file(path)
    end
  end

  let(:styles) do
    document.styles_configuration.styles.select(&:paragraph_style?)
      .to_h { |style| [style.styleId, style.name.val] }
  end

  let(:rendered_paragraphs) do
    document.body.paragraphs.map do |para|
      [para.text, styles.fetch(para.style.value)]
    end
  end

  let(:expected) do
    [
      %w[原案作成者 まえがき段落],
      %w[この規格への意見 まえがき段落],
      %w[まえがき まえがき見出し],
      %w[この規格は，産業標準化法に基づきます。 まえがき段落],
      %w[改正の経緯 まえがき段落],
      ["目　次", "目次見出し"],
      %w[ページ 目次ページ],
      ["1 適用範囲", "序文"],
      %w[本文 段落],
    ]
  end

  it "styles the boilerplate, foreword and contents before clause 1" do
    expect(rendered_paragraphs).to eq(expected)
  end
end
