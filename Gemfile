source "https://rubygems.org"
git_source(:github) { |repo| "https://github.com/#{repo}" }

gemspec

gem "metanorma-mirror", github: "metanorma/metanorma-mirror", branch: "main"
gem "metanorma-iso", github: "metanorma/metanorma-iso",
                     branch: "feat/theme-logo-records"
gem "kaleidl", "~> 0.1"

group :development do
  gem "rubocop-rake", require: false
  gem "rubocop-rspec", require: false
end

eval_gemfile("Gemfile.devel") rescue nil
