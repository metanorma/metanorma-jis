require "spec_helper"
require "metanorma-core"
require "fileutils"

RSpec.describe Metanorma::Jis::Processor do
  registry = Metanorma::Registry.instance
  registry.register(Metanorma::Jis::Processor)
  processor = registry.find_processor(:jis)

  inputxml = <<~INPUT
    <iso-standard xmlns="http://riboseinc.com/isoxml">
    <bibdata type="standard">
    <title language="en" type="main">English</title>
    <title language="en" type="title-main">English</title>
    <title language="fr" type="main">French</title>
    <title language="fr" type="title-main">French</title>
    <docidentifier type="JIS">Z 100</docidentifier>
    <docnumber>1</docnumber>
    <contributor>
    <role type="author"/>
    <organization>
    <name>Japanese Industrial Standards</name>
    <abbreviation>JIS</abbreviation>
    </organization>
    </contributor>
    <contributor>
    <role type="publisher"/>
    <organization>
    <name>Japanese Industrial Standards</name>
    <abbreviation>JIS</abbreviation>
    </organization>
    </contributor>
    <language>fr</language>
    <script>Latn</script>
    <status>
    <stage>60</stage>
    <substage>60</substage>
    </status>
    <copyright>
    <from>#{Time.new.year}</from>
    <owner>
    <organization>
    <name>Japanese Industrial Standards</name>
    <abbreviation>JIS</abbreviation>
    </organization>
    </owner>
    </copyright>
    <ext>
    <doctype>directive</doctype>
    <subdoctype>vocabulary</subdoctype>
             <flavor>jis</flavor>
    <editorialgroup>
    <technical-committee/>
    <subcommittee/>
    <workgroup/>
    </editorialgroup>
    <structuredidentifier>
    <project-number>ISO 1</project-number>
    </structuredidentifier>
    <stagename>International standard</stagename>
    </ext>
    </bibdata>
    <boilerplate>
      <copyright-statement>
        <clause>
          <fmt-title>DOCUMENT PROT&#201;G&#201; PAR COPYRIGHT</fmt-title>
        <p id="boilerplate-year">&#169; ISO 2021</p>

      <p id="boilerplate-message">
    Droits de reproduction r&#233;serv&#233;s. Sauf indication contraire, aucune partie de cette publication ne
    peut &#234;tre reproduite ni utilis&#233;e sous quelque forme que ce soit et par aucun proc&#233;d&#233;, &#233;lectronique
    ou m&#233;canique, y compris la photocopie, l&#8217;affichage sur l&#8217;internet ou sur un Intranet, sans
    autorisation &#233;crite pr&#233;alable. Les demandes d&#8217;autorisation peuvent &#234;tre adress&#233;es &#224; l&#8217;ISO &#224;
    l&#8217;adresse ci-apr&#232;s ou au comit&#233; membre de l&#8217;ISO dans le pays du demandeur.
      </p>

      <p id="boilerplate-address" align="left">
        ISO copyright office<br/>
        Ch. de Blandonnet 8 &#8226; CP 401<br/>
        CH-1214 Vernier, Geneva, Switzerland<br/>
        Phone: +41 22 749 01 11<br/>
        Email: copyright@iso.org<br/>
        Website: www.iso.org
      </p>
        <p id="boilerplate-place">
        Publi&#233; en Suisse
      </p>
    </clause>
      </copyright-statement>


    </boilerplate>
          <sections>
            <terms id="H" obligation="normative" displayorder="1">
            <fmt-title>1&#xA0; Terms, Definitions, Symbols and Abbreviated Terms</fmt-title>
              <term id="J">
                <fmt-name>1.1</fmt-name>
                <fmt-preferred><p>Term2</p></fmt-preferred>
              </term>
            </terms>
          </sections>
    </iso-standard>
  INPUT

  it "registers against metanorma" do
    expect(processor).not_to be nil
  end

  it "registers output formats against metanorma" do
    output = <<~OUTPUT
      [[:doc, "docx"], [:docx, "docx"], [:html, "html"], [:pdf, "pdf"], [:presentation, "presentation.xml"], [:rxl, "rxl"], [:xml, "xml"]]
    OUTPUT
    expect(processor.output_formats.sort.to_s).to be_equivalent_to output.strip
  end

  it "registers version against metanorma" do
    expect(processor.version.to_s).to match(%r{^Metanorma::Jis })
  end

  it "generates IsoDoc XML from a blank document" do
    input = <<~INPUT
      #{ASCIIDOC_BLANK_HDR}
    INPUT
    output = <<~OUTPUT
        #{BLANK_HDR}
        #{BOILERPLATE}
        <sections/>
      </metanorma>
    OUTPUT
    expect(strip_guid(processor.input_to_isodoc(input, nil)))
      .to be_xml_equivalent_to output
  end

  it "converts a blank document" do
    input = <<~INPUT
      = Document title
      Author
      :docfile: test.adoc
      :novalid:
      :docnumber: 0

      == Clause
    INPUT

    output = <<~"OUTPUT"
      #{BLANK_HDR}
      #{BOILERPLATE}
      <sections>
          <clause id="_" inline-header="false" obligation="normative">
            <title id="_">Clause</title>
          </clause>
        </sections>
      </metanorma>
    OUTPUT

    FileUtils.rm_f "test.html"
    FileUtils.rm_f %w[test.doc test.docx]
    FileUtils.rm_f "test.pdf"
    expect(strip_guid(Asciidoctor.convert(input, *OPTIONS)))
      .to be_xml_equivalent_to output
    expect(File.exist?("test.html")).to be true
    # .docx once metanorma/metanorma-iso#2127 is released, .doc before
    expect(Dir["test.{doc,docx}"]).not_to be_empty
    expect(File.exist?("test.pdf")).to be true
  end

  it "writes :doc as a DOCX package under a .docx name" do
    FileUtils.rm_f "test.doc"
    FileUtils.rm_f "test.docx"
    processor.output(inputxml, "test.xml", "test.doc", :doc)
    expect(File.binread("test.docx", 2)).to eq "PK"
    expect(File.exist?("test.doc")).to be false
  end

  it "writes the shared :doc and :docx target one at a time" do
    running = 0
    peak = 0
    adapter = instance_double(Metanorma::Jis::Docx::Adapter)
    allow(adapter).to receive(:convert) do
      peak = [peak, running += 1].max
      sleep 0.2
      running -= 1
    end
    allow(Metanorma::Jis::Docx::Adapter).to receive(:new).and_return(adapter)
    %i[doc docx].map do |format|
      Thread.new do
        processor.output(inputxml, "test.xml", "test.docx", format)
      end
    end.each(&:join)
    expect(peak).to eq 1
  end

  it "generates HTML from Metanorma XML" do
    FileUtils.rm_f "test.xml"
    FileUtils.rm_f "test.html"
    processor.output(inputxml, "test.xml", "test.html", :html)
    expect(strip_guid(File.read("test.html", encoding: "utf-8")
      .gsub(%r{^.*<main}m, "<main")
      .gsub(%r{</main>.*}m, "</main>")))
      .to be_xml_equivalent_to <<~OUTPUT
        <main class="doc-content" id="doc-content" role="main"><div class="main-section"><section class="title-section" aria-label="Cover">
          <p class="cover-publisher">日本産業規格</p>
          <p class="cover-doc-id">Z 100</p>
          <h1 class="cover-title">French</h1>
          <div class="coverpage-stage-block"><p><span class="coverpage-maturity" id="60">60</span></p></div>
  
        </section>
        <section class="theme-intro" aria-label="Publication notices">
          <div class="prefatory-section"><div class="boilerplate-copyright"><h1>DOCUMENT PROTÉGÉ PAR COPYRIGHT</h1><p id="boilerplate-year">© ISO 2021</p>
        <p id="boilerplate-message">
        Droits de reproduction réservés. Sauf indication contraire, aucune partie de cette publication ne
        peut être reproduite ni utilisée sous quelque forme que ce soit et par aucun procédé, électronique
        ou mécanique, y compris la photocopie, l’affichage sur l’internet ou sur un Intranet, sans
        autorisation écrite préalable. Les demandes d’autorisation peuvent être adressées à l’ISO à
        l’adresse ci-après ou au comité membre de l’ISO dans le pays du demandeur.
          </p>
        <p id="boilerplate-address" style="text-align: left">
            ISO copyright office<br />
            Ch. de Blandonnet 8 • CP 401<br />
            CH-1214 Vernier, Geneva, Switzerland<br />
            Phone: +41 22 749 01 11<br />
            Email: copyright@iso.org<br />
            Website: www.iso.org
          </p>
        <p id="boilerplate-place">
            Publié en Suisse
          </p>
        </div></div><hr class="cover-separator" />
        </section>
        <p class="doc-title">
        <span class="title-text">French</span>
        </p>
        <div id="H"><h1>1  Terms, Definitions, Symbols and Abbreviated Terms</h1><div id="J" data-term-name="Term2"><h2 class="TermNum">1.1</h2>
        <p>Term2</p>
        </div></div></div></main>
      OUTPUT
  end
end
