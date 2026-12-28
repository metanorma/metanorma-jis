require "spec_helper"

RSpec.describe Metanorma::Jis::Validate do
  def convert(attributes)
    input = "#{VALIDATING_BLANK_HDR.rstrip}\n#{attributes}\n"
    expect { Asciidoctor.convert(input, *OPTIONS) }
  end

  def report(message)
    output(message).to_stderr
  end

  def editorial_messages
    Regexp.union("legal route", "Patent holder", "part list",
                 "are not consecutive", "TR/TS type")
  end

  it "accepts valid editorial metadata" do
    convert(<<~ATTRS).not_to report(editorial_messages)
      :doctype: technical-specification
      :legal-route: article-14
      :tr-ts-type: TS type-2
      :patent-state: confirmed
      :patent-holder: First holder
      :part-title-1: 第1部
      :part-title-2: 第2部
      :part-title-3: 第3部
    ATTRS
  end

  it "accepts a TR type on a technical report, and a patent with no holder" do
    convert(<<~ATTRS).not_to report(editorial_messages)
      :doctype: technical-report
      :tr-ts-type: TR
      :patent-state: unconfirmed
    ATTRS
  end

  it "reports an unknown legal route" do
    convert(":legal-route: article-13")
      .to report(/article-13 is not a recognised legal route/)
  end

  it "reports a patent holder whose patent is not confirmed" do
    convert(<<~ATTRS).to report(/Patent holder First holder requires/)
      :patent-state: unconfirmed
      :patent-holder: First holder
    ATTRS
  end

  it "reports a repeated part number" do
    convert(<<~ATTRS).to report(/Part number 1 is repeated in the part list/)
      :part-title-1: 第1部
      :part-title-01: 第1部
    ATTRS
  end

  it "reports a gap in the part list" do
    convert(<<~ATTRS).to report(/Part numbers 1, 3 are not consecutive/)
      :part-title-3: 第3部
      :part-title-1: 第1部
    ATTRS
  end

  it "reports a TS type on a document that is not a TS" do
    convert(":tr-ts-type: TS type-1")
      .to report(/type TS type-1 is not consistent with document type japanese/)
  end

  it "reports a TR type on a technical specification" do
    convert(<<~ATTRS).to report(/type TR is not consistent with document type/)
      :doctype: technical-specification
      :tr-ts-type: TR
    ATTRS
  end
end
