# frozen_string_literal: true

module Metanorma
  module Jis
    module Html
      # JIS documents render iso-style: the JIS root and annex
      # register alongside the ISO classes the parent renderer covers
      # (exact-class dispatch, OGC pattern).
      class Renderer < Metanorma::Iso::Html::Renderer
        # --- Flavor theme wiring ---

        # Per-class flavor theme dir (the iso#1929 convention): this
        # subclass declares its own gem's dir — subclasses do not
        # inherit ISO's.
        @theme_dir = THEME_DIR

        class << self
          attr_accessor :theme_dir
        end

        # The flavor's own theme dir, loaded through the same
        # Theme.from_theme_dir path the harness's theme_override seam
        # uses (BaseRenderer#load_theme_override): JIS rendering reads
        # this gem's theme.yaml + templates/ directly and never falls
        # back to the engine's data/themes copies. An explicit `theme:`
        # passed to Generator.generate still wins.
        def resolve_theme
          return load_theme_override(@theme_override) if @theme_override

          if (dir = self.class.theme_dir)
            Metanorma::Html::Theme.from_theme_dir(dir)
          else
            Metanorma::Html::Theme.load(flavor_name)
          end
        end

        register_render "Metanorma::Jis::Document::Root", :render_document
        register_render "Metanorma::Jis::Document::Sections::JisAnnexSection",
                        :render_annex

        def render_note(note, **)
          return super unless note.type_attr == "units"

          attrs = element_attrs(id: note.id, class: "UnitStatement",
                                style: "text-align: right")
          value = note.content.map { |p| render_mixed_inline(p) }.join
          "<p#{attrs}>#{Metanorma::Jis.units_prefix(language)}#{value}</p>"
        end

        # The standard figure drop puts notes after the caption. Give it
        # the ordinary notes and put units before the image instead.
        def render_figure(figure, **)
          units, notes = Array(safe_attr(figure, :note)).partition do |note|
            note.type_attr == "units"
          end
          return super if units.empty?
          return if skip_coverpage_node?(figure)

          drop = figure_drop(figure, notes)
          drop.image_html.prepend(units.map { |note| render_note(note) }.join)
          render_liquid("_figure.html.liquid", { "block" => drop })
        end

        def figure_drop(figure, notes)
          copy = figure.dup
          copy.note = notes
          Metanorma::Html::Drops::FigureDrop.from_model(
            copy, renderer: renderer_context
          )
        end

        # JIS presentation XML writes its own middle title into <sections>
        # (the standard designation and number lines, and the title in
        # the document language). Render those paragraphs in place of the
        # ISO title synthesized from the English bibdata title. Paragraphs
        # without a displayorder are not displayed, so they do not count.
        def render_doc_title(doc)
          return nil if middle_title_paragraphs?(doc)

          super
        end

        def middle_title_paragraphs?(doc)
          Array(safe_attr(doc.sections, :p)).any? do |p|
            title_paragraph?(p) && safe_attr(p, :displayorder)
          end
        end
      end
    end
  end
end
