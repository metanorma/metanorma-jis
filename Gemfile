source "https://rubygems.org"
git_source(:github) { |repo| "https://github.com/#{repo}" }

gemspec


gem "metanorma-standoc", "~> 3.5.42"
gem "metanorma-document", "~> 0.5.15"
gem "isodoc", "~> 3.7.46"
# The render engine ships inside the consolidated relaton gem (the
# standalone relaton-render repo is archived; its released 3.0 gem is
# frozen on the pre-reconciliation JIS forms), whose bundled styles
# carry the JIS-approved instances (metanorma-jis#551); 3.1.8 is the
# first release carrying them.
gem "relaton", "~> 3.1.22"
gem "pubid", "~> 2.0"

eval_gemfile("Gemfile.devel") rescue nil

gem "metanorma-mirror", github: "metanorma/metanorma-mirror", branch: "main" # TEMPORARY audit chain
# TEMPORARY pin: the logo records schema wave — the iso theme yaml
# migration (metanorma-iso#1929) lives on that branch; flip to main
# once it merges.
gem "metanorma-iso", github: "metanorma/metanorma-iso",
                     branch: "feat/theme-logo-records"
gem "metanorma-utils", "~> 2.0" # GcBudget + table cell buffer
gem "metanorma-core", "~> 0.2.7" # published flavor/taste table (metanorma-core#18)
gem "mn-requirements", "~> 0.5.17" # 0.5.17 drops relaton-render: the frozen 3.0 gem carried the pre-reconciliation JIS styles and shadowed the relaton gem's engine (metanorma-jis#551)
gem "lutaml-model", "~> 0.8.211"  # tracking; relaton floors ~> 0.8.113

# kaleidl loads the LADL label-style profile carried as data under lib/
# (metanorma-document#215 item 5); dev-bundle test dependency only
gem "kaleidl", "~> 0.1"

# Plugins that the cimas-managed .rubocop.yml loads
gem "rubocop-rake"
gem "rubocop-rspec"
