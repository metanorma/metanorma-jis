source "https://rubygems.org"
git_source(:github) { |repo| "https://github.com/#{repo}" }

gemspec

gem "metanorma-mirror", github: "metanorma/metanorma-mirror", branch: "main"
# feat/theme-logo-records predates the metanorma ~> 3.0.1 migration;
# the migrated chore branch serves until the post-migration release.
gem "metanorma-iso", github: "metanorma/metanorma-iso",
                     branch: "chore/metanorma-3-0-floor"
gem "kaleidl", "~> 0.1"

eval_gemfile("Gemfile.devel") rescue nil
