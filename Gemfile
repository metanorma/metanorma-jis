source "https://rubygems.org"

gemspec

# Windows needs the ZIP stream cleanup in metanorma/uniword#177.
gem "uniword", git: "https://github.com/metanorma/uniword.git", branch: "main"

group :development, :test do
  gem "sassc-embedded", "~> 1"
end

group :development do
  gem "rubocop-rake", require: false
  gem "rubocop-rspec", require: false
end

eval_gemfile("Gemfile.devel") rescue nil
