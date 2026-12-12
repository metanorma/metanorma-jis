source "https://rubygems.org"
git_source(:github) { |repo| "https://github.com/#{repo}" }

gemspec

gem "metanorma-mirror", github: "metanorma/metanorma-mirror", branch: "main"
gem "metanorma-iso", "~> 3.5.58"
gem "kaleidl", "~> 0.1"

eval_gemfile("Gemfile.devel") rescue nil
