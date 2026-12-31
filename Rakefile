require "bundler/gem_tasks"
require "rspec/core/rake_task"
require "metanorma/gem_tasks"

Metanorma::GemTasks.install

# The suite runs in separate processes so memory growth in the rendering
# specs cannot accumulate across the whole run — the single-process run
# OOMs the Windows CI runners (metanorma-jis#584).
RSpec::Core::RakeTask.new(:spec_docx) do |t|
  t.pattern = "spec/isodoc/jis/docx/**/*_spec.rb"
  # The table renderer spec allocates without bound — two tiny examples grow
  # past 2.8 GB and are OOM-killed on every platform (metanorma-jis#584).
  t.exclude_pattern = "spec/isodoc/jis/docx/table_renderer_spec.rb"
end

RSpec::Core::RakeTask.new(:spec_isodoc) do |t|
  t.pattern = "spec/isodoc/**/*_spec.rb"
  t.exclude_pattern = "spec/isodoc/jis/docx/**/*_spec.rb"
end

RSpec::Core::RakeTask.new(:spec_rest) do |t|
  t.pattern = "spec/**/*_spec.rb"
  t.exclude_pattern = "spec/isodoc/**/*_spec.rb"
end

task spec: %i[spec_docx spec_isodoc spec_rest]

task default: :spec
