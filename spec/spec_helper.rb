require "simplecov"
SimpleCov.start do
  add_filter "/spec/"
end

require "bundler/setup"
require "tmpdir"

# Keep Moxml on Leptris (leptris#1559). Specs also use Nokogiri directly
# to inspect generated XML and HTML.
require "moxml"
Moxml.configure { |c| c.adapter = :leptris }
require "nokogiri"
require "asciidoctor"
require "metanorma-jis"
require "rspec/matchers"
require "canon/rspec_matchers"
require "metanorma-core"
require "metanorma/jis"
require "relaton/iso"
require "canon"

Canon::Config.instance.profile = :metanorma
require "isodoc/spec_helpers/canon_html_input_guard"

RSpec.configure do |config|
  # These conversions write test.* and validation diagnostics relative to
  # the working directory. Keep both out of the gem's source tree.
  conversion_specs = %r{spec/metanorma/(?:base|processor)_spec\.rb\z}
  config.around(:example, file_path: conversion_specs) do |example|
    Dir.mktmpdir { |dir| Dir.chdir(dir) { example.run } }
  end

  # Enable flags like --only-failures and --next-failure
  config.example_status_persistence_file_path = ".rspec_status"

  # Disable RSpec exposing methods globally on `Module` and `main`
  config.disable_monkey_patching!

  config.expect_with :rspec do |c|
    c.syntax = :expect
  end
end

def metadata(xml)
  xml.sort.to_h.delete_if do |k, v|
    k.to_s == "bibdata" || v.nil? || (v.respond_to?(:empty?) && v.empty?)
  end
end

def strip_guid(xml)
  xml.gsub(%r{ id="_[^"]+"}, ' id="_"')
    .gsub(%r{ semx-id="[^"]*"}, '')
    .gsub(%r{ original-id="_[^"]+"}, ' original-id="_"')
    .gsub(%r{ target="_[^"]+"}, ' target="_"')
    .gsub(%r{ source="_[^"]+"}, ' source="_"')
    .gsub(%r{ container="_[^"]+"}, ' container="_"')
    .gsub(%r{ name="_[^"]+"}, ' name="_"')
    .gsub(%r( href="#_?[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12,13}"), ' href="#_"')
    .gsub(%r( href="#(fn:|ftn)_?[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12,13}"), ' href="#fn:_"')
    .gsub(%r( href="#_?[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12,13}a\)"), ' href="#_"')
    .gsub(%r( id="[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{13}"), ' id="_"')
    .gsub(%r( id="[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}a\)"), ' id="_"')
    .gsub(%r( id="ftn[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{13}"), ' id="ftn_"')
    .gsub(%r( id="(fn:|ftn)_?[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12,13}"), ' id="fn:_"')
    .gsub(%r( id="fn:[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}a\)"), ' id="fn:_"')
    .gsub(%r[ src="([^/]+)/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\.], ' src="\\1/_.')
    .gsub(%r{<fetched>[^<]+</fetched>}, "<fetched/>")
    .gsub(%r{ schema-version="[^"]+"}, "")
end

ASCIIDOC_BLANK_HDR = <<~HDR.freeze
  = Document title
  Author
  :docfile: test.adoc
  :nodoc:
  :novalid:
  :no-isobib:
  :docnumber: 0

HDR

ISOBIB_BLANK_HDR = <<~HDR.freeze
  = Document title
  Author
  :docfile: test.adoc
  :nodoc:
  :novalid:
  :no-isobib-cache:
  :docnumber: 0

HDR

FLUSH_CACHE_ISOBIB_BLANK_HDR = <<~HDR.freeze
  = Document title
  Author
  :docfile: test.adoc
  :nodoc:
  :novalid:
  :flush-caches:
  :docnumber: 0

HDR

CACHED_ISOBIB_BLANK_HDR = <<~HDR.freeze
  = Document title
  Author
  :docfile: test.adoc
  :nodoc:
  :novalid:
  :docnumber: 0

HDR

LOCAL_CACHED_ISOBIB_BLANK_HDR = <<~HDR.freeze
  = Document title
  Author
  :docfile: test.adoc
  :nodoc:
  :novalid:
  :local-cache-only: spec/relatondb
  :docnumber: 0

HDR

VALIDATING_BLANK_HDR = <<~HDR.freeze
  = Document title
  Author
  :docfile: test.adoc
  :nodoc:
  :no-isobib:
  :docnumber: 0

HDR

def middle_title(word, number = "", year = "")
  yr = ""
  year and !year.blank? and yr = <<~YR
    :
      <span class="EffectiveYear">#{year}</span>
  YR
  <<~HDR
    <p class="JapaneseIndustrialStandard">日本工業規格#{word ? '<span style="mso-tab-count:1">  </span>' * 7 : '             '}<span class="JIS">JIS</span></p>
    <p class="StandardNumber">
        #{word ? '<span style="mso-tab-count:1">  </span>' : ' '} #{number}#{yr}
    </p>
    <p class="IDT"></p>
  HDR
end

TERMS_BOILERPLATE = "".freeze

def boilerplate_read(file)
  conv = Metanorma::Jis::Converter.new(:jis, {})
  cl = Metanorma::Jis::Cleanup.new(conv)
  HTMLEntities.new.decode(
    cl.boilerplate_file_restructure(file)
    .to_xml.gsub(/<(\/)?sections>/, "<\\1boilerplate>")
      .gsub(/ id="_[^"]+"/, " id='_'"),
  )
end

ASCIIDOCTOR_ISO_DIR = Pathname
  .new(File.dirname(__FILE__)) / "../lib/metanorma/jis"

BOILERPLATE_EN =
  boilerplate_read(
    File.read(ASCIIDOCTOR_ISO_DIR / "boilerplate-en.adoc", encoding: "utf-8")
      .gsub(/\{\{ agency \}\}/, "JIS")
      .gsub(/\{\{ docyear \}\}/, Date.today.year.to_s)
      .gsub(/(?<=\p{Alnum})'(?=\p{Alpha})/, "’"),
  ).freeze

BOILERPLATE =
  boilerplate_read(
    File.read(ASCIIDOCTOR_ISO_DIR / "boilerplate-ja.adoc", encoding: "utf-8")
    .gsub(/\{\{ agency \}\}/, "JIS")
  .gsub(/\{\{ revdate \}\}/, "")
  .gsub(/\{\{ announceddate \}\}/, "")
  .gsub("{{ publisheddate }}", "")
  .gsub(/\{\{ investigative-organization \}\}/, "日本工業規格")
  .gsub(/\{\{ investigative-committee \}\}/, "")
  .gsub(/\{\{ investigative-committee-representative-name \}\}/, "")
  .gsub(/\{\{ investigative-committee-representative-role \}\}/, "")
  .gsub(/\{% if.+?\{% endif %\}/, "")
    .gsub(/\{\{ docyear \}\}/, Date.today.year.to_s)
    .gsub(/(?<=\p{Alnum})'(?=\p{Alpha})/, "’"),
  ).freeze

BLANK_HDR = <<~"HDR".freeze
  <metanorma xmlns="https://www.metanorma.org/ns/standoc" type="semantic" version="#{Metanorma::Jis::VERSION}" flavor="jis">
  <bibdata type="standard">
      <docidentifier primary="true" type="JIS">0:#{Date.today.year}</docidentifier>
    <docnumber>0</docnumber>
    <contributor>
      <role type="author"/>
      <organization>
          <name language="ja">日本工業規格</name>
          <name language="en">Japanese Industrial Standards</name>
        <abbreviation>JIS</abbreviation>
      </organization>
    </contributor>
    <contributor>
      <role type="publisher"/>
      <organization>
          <name language="ja">日本工業規格</name>
          <name language="en">Japanese Industrial Standards</name>
        <abbreviation>JIS</abbreviation>
      </organization>
    </contributor>
    <language>ja</language>
    <script>Jpan</script>
    <status>
    <stage>60</stage>
    <substage>60</substage>
    </status>
    <copyright>
      <from>#{Time.new.year}</from>
      <owner>
        <organization>
            <name language="ja">日本工業規格</name>
            <name language="en">Japanese Industrial Standards</name>
          <abbreviation>JIS</abbreviation>
        </organization>
      </owner>
    </copyright>
    <ext>
      <doctype>japanese-industrial-standard</doctype>
      <flavor>jis</flavor>
           <structuredidentifier>
       <project-number>0</project-number>
     </structuredidentifier>
    </ext>
  </bibdata>
  <metanorma-extension>
      <semantic-metadata>
         <stage-published>true</stage-published>
      </semantic-metadata>
      <presentation-metadata>
               <toc-heading-levels>2</toc-heading-levels>
         <html-toc-heading-levels>2</html-toc-heading-levels>
         <doc-toc-heading-levels>3</doc-toc-heading-levels>
         <pdf-toc-heading-levels>3</pdf-toc-heading-levels>
    </presentation-metadata>
  </metanorma-extension>
HDR

def blank_hdr_gen
  <<~"HDR"
    #{BLANK_HDR}
    #{BOILERPLATE}
  HDR
end

HTML_HDR = <<~HDR.freeze
  <html xmlns:epub="http://www.idpf.org/2007/ops" lang="en">
    <head/>
    <body lang="en">
      <div class="title-section">
        <p>&#160;</p>
      </div>
      <br/>
      <div class="prefatory-section">
        <p>&#160;</p>
      </div>
      <br/>
      <div class="main-section">
HDR

OPTIONS = [backend: :jis, header_footer: true].freeze

def presxml_options
  { semanticxmlinsert: "false" }
end

def mock_pdf
  allow(Mn2pdf).to receive(:convert) do |url, output, _c, _d|
    FileUtils.cp(url.gsub('"', ""), output.gsub('"', ""))
  end
end

private

def get_xml(search, code, opts)
  c = code.gsub(%r{[/\s:-]}, "_").sub(%r{_+$}, "").downcase
  o = opts.keys.join "_"
  file = "spec/examples/#{[c, o].join '_'}.xml"
  if File.exist? file
    File.read file
  else
    result = search.call(code)
    hit = result&.first&.first
    xml = hit.to_xml nil, opts
    File.write file, xml
    xml
  end
end
