# frozen_string_literal: true

require "metanorma/iso/html"

module Metanorma
  module Jis
    # HTML format slice for the flavor: the renderer, registered with
    # the harness from jis/document.rb. Renders iso-style; the JIS root
    # uses the ISO section classes (parent-registered) plus the JIS
    # annex.
    module Html
      autoload :Renderer, "#{__dir__}/html/renderer"

      # The flavor's full theme directory: theme.yaml and templates/
      # under themes/jis/. Palette keys not declared here inherit from
      # the parent theme through the extends chain.
      THEMES_DIR = File.expand_path("themes", __dir__).freeze
      THEME_DIR = File.join(THEMES_DIR, "jis").freeze

      # The JIS flavor owns its presentation theme: register it so
      # metanorma-document resolves Theme.load(:jis) to this gem's copy
      # (metanorma-document#219: the engine carries no brand themes).
      Metanorma::Html::Theme.register_themes_dir(THEMES_DIR)
    end
  end
end
