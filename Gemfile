source "https://rubygems.org"

gemspec

group :development, :test do
  gem "sassc-embedded", "~> 1"
end

group :development do
  gem "rubocop-rake", require: false
  gem "rubocop-rspec", require: false
end

eval_gemfile("Gemfile.devel") rescue nil
