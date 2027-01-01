require "spec_helper"
require "fileutils"
require "json"

RSpec.describe Metanorma::Jis do
  it "validates document against Metanorma XML schema" do
    FileUtils.rm_f "test.diagnostics.json"
    Asciidoctor.convert(<<~"INPUT", *OPTIONS)
      = A
      X
      :docfile: test.adoc
      :no-pdf:

      [align=mid-air]
      Para
    INPUT
    # leptris (unlike Jing) drops the attribute diagnostic when the element
    # is also position-invalid: leptris#1704
    report = JSON.parse(File.read("test.diagnostics.json", encoding: "utf-8"))
    expect(report["diagnostics"].map { |d| d["message"] })
      .to include(a_string_including('element "p" not allowed anywhere'))
  end
end
