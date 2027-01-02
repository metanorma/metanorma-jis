require "spec_helper"

RSpec.describe Metanorma::Jis::Document::Metadata::JisBibliographicItem do # rubocop:disable RSpec/SpecFilePathFormat
  let(:parsed) { described_class.from_xml(bibdata).ext }

  let(:ext) do
    <<~XML
      <ext>
        <doctype>technical-specification</doctype>
        <flavor>jis</flavor>
        <revision-type>revision</revision-type>
        <legal-route>article-12</legal-route>
        <based-on-association-standard>
          <docidentifier type="JEITA">JEITA ED-0001</docidentifier>
          <name>Association standard name</name>
        </based-on-association-standard>
        <proposer>First proposer</proposer>
        <proposer>Second proposer</proposer>
        <tr-ts-type>TS type-2</tr-ts-type>
        <competent-minister>経済産業大臣</competent-minister>
        <competent-minister>国土交通大臣</competent-minister>
        <drafter>
          <name>一般財団法人日本規格協会</name>
          <address>東京都港区三田3-13-12</address>
          <phone>03-0000-0000</phone>
        </drafter>
        <drafter>
          <name>Second drafter</name>
        </drafter>
        #{patents_and_parts}
      </ext>
    XML
  end

  let(:patents_and_parts) do
    <<~XML
      <patent state="confirmed">
        <holder-name>First holder</holder-name>
        <holder-address>東京都港区三田3-13-12</holder-address>
      </patent>
      <patent state="unconfirmed">
        <holder-name>Second holder</holder-name>
        <holder-address>Second address</holder-address>
      </patent>
      <parts>
        <part number="1">
          <title-ja>第1部：一般事項</title-ja>
          <title-en>Part 1: General</title-en>
        </part>
        <part number="2">
          <title-ja>第2部：試験方法</title-ja>
          <title-en>Part 2: Test methods</title-en>
        </part>
        <part number="3">
          <title-ja>第3部：要求事項</title-ja>
          <title-en>Part 3: Requirements</title-en>
        </part>
      </parts>
    XML
  end

  let(:bibdata) do
    <<~XML
      <bibdata type="standard">
        <title language="en" type="main">Title</title>
        <docidentifier type="JIS">JIS X 0001</docidentifier>
        #{ext}
      </bibdata>
    XML
  end

  let(:document) do
    <<~XML
      <metanorma xmlns="https://www.metanorma.org/ns/standoc" type="semantic" version="1.0" schema-version="v2.0.0" flavor="jis">
        #{bibdata}
        <sections>
          <clause id="_c1" type="scope"><title id="_t1">Scope</title><p id="_p1">Text</p></clause>
          <clause id="_c2"><title id="_t2">Clause</title><p id="_p2">Text</p></clause>
          <clause id="_c3"><title id="_t3">Clause</title><p id="_p3">Text</p></clause>
        </sections>
      </metanorma>
    XML
  end

  def extension
    Metanorma::Jis::Document::Metadata::JisBibDataExtensionType
  end

  def grammar
    path = File.join(__dir__, "../../../lib/metanorma/jis/relaton-jis.rng")
    Moxml.new.parse(File.read(path))
  end

  def schema_errors(xml)
    schema = File.join(__dir__, "../../../lib/metanorma/jis/jis.rng")
    context = Moxml.new
    context.relaxng_file(schema).validate(context.parse(xml))
  end

  it "types the enumerated JIS ext elements" do
    expect(parsed).to have_attributes(
      revision_type: "revision", legal_route: "article-12",
      tr_ts_type: "TS type-2"
    )
  end

  it "types the association standard" do
    expect(parsed.based_on_association_standard.name)
      .to eq("Association standard name")
  end

  it "types repeated proposers and ministers as lists" do
    expect(parsed).to have_attributes(
      proposer: ["First proposer", "Second proposer"],
      competent_minister: %w(経済産業大臣 国土交通大臣),
    )
  end

  it "types the names of the drafters" do
    expect(parsed.drafter.map(&:name))
      .to eq(["一般財団法人日本規格協会", "Second drafter"])
  end

  it "types the address and phone of a drafter" do
    expect(parsed.drafter.first).to have_attributes(
      address: "東京都港区三田3-13-12", phone: "03-0000-0000",
    )
  end

  it "round-trips the JIS ext elements" do
    output = described_class.from_xml(bibdata).to_xml
    expect(output).to be_xml_equivalent_to(bibdata)
  end

  it "keeps plain and structured drafters together before patent notices" do
    xml = bibdata.sub("<drafter>", "<drafter>Plain text</drafter><drafter>")
    expect(described_class.from_xml(xml).to_xml).to be_xml_equivalent_to(xml)
  end

  context "with a plain-text drafter" do
    def item
      described_class.from_xml(
        '<bibdata type="standard"><ext><drafter>Old</drafter></ext></bibdata>',
      )
    end

    it "writes only the public drafter field in JSON" do
      expect(JSON.parse(item.to_json).fetch("ext")).to eq("drafter" => ["Old"])
    end

    it "writes only the public drafter field in YAML" do
      expect(YAML.safe_load(item.to_yaml).fetch("ext"))
        .to eq("drafter" => ["Old"])
    end

    it "keeps the edited YAML drafter when writing XML" do
      data = YAML.safe_load(item.to_yaml)
      data["ext"]["drafter_elements"] = [{ "text" => "Old" }]
      data["ext"]["drafter"] = ["New"]
      expect(described_class.from_yaml(data.to_yaml).to_xml)
        .to be_xml_equivalent_to(item.to_xml.sub("Old", "New"))
    end
  end

  context "with an indented structured drafter" do
    let(:bibdata) do
      <<~XML
        <bibdata type="standard">
          <ext>
            <drafter>
              <name>D</name>
              <address>A</address>
            </drafter>
          </ext>
        </bibdata>
      XML
    end

    def item
      described_class.from_xml(bibdata)
    end

    it "keeps indentation out of JSON" do
      expect(JSON.parse(item.to_json).dig("ext", "drafter"))
        .to eq([{ "name" => "D", "address" => "A" }])
    end

    it "keeps indentation out of YAML" do
      expect(YAML.safe_load(item.to_yaml).dig("ext", "drafter"))
        .to eq([{ "name" => "D", "address" => "A" }])
    end

    it "keeps indentation out of the hash" do
      expect(item.to_hash.dig("ext", "drafter"))
        .to eq([{ "name" => "D", "address" => "A" }])
    end

    it "round-trips XML through YAML without adding text to the drafter" do
      expect(described_class.from_yaml(item.to_yaml).to_xml)
        .to be_xml_equivalent_to(bibdata)
    end
  end

  it "round-trips a drafter with only an address" do
    xml = <<~XML
      <bibdata><ext><drafter><address>A</address></drafter></ext></bibdata>
    XML
    expect(described_class.from_xml(xml).to_xml).to be_xml_equivalent_to(xml)
  end

  it "keeps structured and plain-text drafters in order inside bibdata" do
    xml = '<bibdata type="standard"><ext>' \
          "<drafter><name>Committee</name><phone>123</phone></drafter>" \
          "<drafter>Secretariat</drafter></ext></bibdata>"
    expect(described_class.from_xml(xml).to_xml).to be_xml_equivalent_to(xml)
  end

  it "writes single plain-text values set on the model" do
    ext = parsed.class.new(proposer: "P", competent_minister: "M", drafter: "D")
    expect(ext.to_xml).to be_xml_equivalent_to(
      "<ext><proposer>P</proposer>" \
      "<competent-minister>M</competent-minister><drafter>D</drafter></ext>",
    )
  end

  it "leaves absent editorial fields nil for cover fallbacks" do
    empty = extension.from_xml("<ext/>")
    expect(empty).to have_attributes(drafter: nil, proposer: nil,
                                     competent_minister: nil)
  end

  it "discards indentation around drafter details", :aggregate_failures do
    xml = "<ext>\n  <drafter>\n    <name>C</name>\n  </drafter>\n</ext>"
    model = extension.from_xml(xml)
    expect(model.to_hash).to eq("drafter" => [{ "name" => "C" }])
    expect(extension.from_yaml(model.to_yaml).to_xml)
      .to be_xml_equivalent_to("<ext><drafter><name>C</name></drafter></ext>")
  end

  it "retains a drafter's contact details without a name" do
    xml = "<ext><drafter><address>A</address><phone>1</phone></drafter></ext>"
    expect(extension.from_xml(xml).drafter)
      .to match([have_attributes(address: "A", phone: "1")])
  end

  it "reads and writes the singular drafter key", :aggregate_failures do
    model = extension.from_yaml("drafter:\n- name: N\n")
    expect(model.to_xml)
      .to be_xml_equivalent_to("<ext><drafter><name>N</name></drafter></ext>")
    expect(model.to_hash).to eq("drafter" => [{ "name" => "N" }])
  end

  it "preserves a plain-text drafter in YAML and hashes", :aggregate_failures do
    model = extension.from_yaml("drafter: D\n")
    expect(model.drafter).to eq("D")
    expect(model.to_hash).to eq("drafter" => ["D"])
    expect(model.to_xml)
      .to be_xml_equivalent_to("<ext><drafter>D</drafter></ext>")
  end

  it "accepts the JIS ext elements in jis.rng" do
    expect(schema_errors(document)).to be_empty
  end

  it "types the patent notices with their states" do
    expect(parsed.patent.map(&:state)).to eq(%w(confirmed unconfirmed))
  end

  it "types the patent holders' names" do
    expect(parsed.patent.map(&:holder_name))
      .to eq(["First holder", "Second holder"])
  end

  it "types the patent holders' addresses" do
    expect(parsed.patent.map(&:holder_address))
      .to eq(["東京都港区三田3-13-12", "Second address"])
  end

  it "types the part list with its numbers in order" do
    expect(parsed.parts.part.map(&:number)).to eq(%w(1 2 3))
  end

  it "types the Japanese part titles" do
    expect(parsed.parts.part.map(&:title_ja))
      .to eq(%w(第1部：一般事項 第2部：試験方法 第3部：要求事項))
  end

  it "types the English part titles" do
    expect(parsed.parts.part.map(&:title_en))
      .to eq(["Part 1: General", "Part 2: Test methods",
              "Part 3: Requirements"])
  end

  it "round-trips both patent notices and the three-part list" do
    xml = bibdata.sub(ext, "<ext>#{patents_and_parts}</ext>\n")
    expect(described_class.from_xml(xml).to_xml).to be_xml_equivalent_to(xml)
  end

  it "round-trips a patent notice stating there is no patent" do
    xml = bibdata.sub(ext, %(<ext><patent state="none"/></ext>\n))
    expect(described_class.from_xml(xml).to_xml).to be_xml_equivalent_to(xml)
  end

  it "rejects a part with a missing or empty number in jis.rng" do
    ["", %( number="")].each do |number|
      xml = document.sub(%( number="2"), number)
      expect(schema_errors(xml)).not_to be_empty
    end
  end

  it "enumerates the patent states in the grammar" do
    path = "//r:element[@name='patent']/r:attribute/r:choice/r:value"
    declared = grammar.xpath(path,
                             "r" => "http://relaxng.org/ns/structure/1.0")
    expect(declared.map(&:text)).to eq(%w(confirmed unconfirmed none))
  end

  # leptris does not enforce RELAX NG <value> choices, so check the
  # enumerations as declared in the grammar
  {
    "revision-type" => %w(establishment revision),
    "legal-route" => %w(article-11 article-12 article-14 article-15),
    "tr-ts-type" => ["TR", "TS type-1", "TS type-2"],
  }.each do |element, values|
    it "enumerates the values of #{element} in the grammar" do
      path = "//r:element[@name='#{element}']/r:choice/r:value"
      declared = grammar.xpath(path,
                               "r" => "http://relaxng.org/ns/structure/1.0")
      expect(declared.map(&:text)).to eq(values)
    end
  end
end
