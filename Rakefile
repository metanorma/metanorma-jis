require "bundler/gem_tasks"
require "rspec/core/rake_task"
require "isodoc/gem_tasks"

IsoDoc::GemTasks.install

# The suite runs in separate processes so memory growth in the rendering
# specs cannot accumulate across the whole run — the single-process run
# OOMs the Windows CI runners (metanorma-jis#584).
RSpec::Core::RakeTask.new(:spec_docx) do |t|
  t.pattern = "spec/isodoc/jis/docx/**/*_spec.rb"
end

RSpec::Core::RakeTask.new(:spec_isodoc) do |t|
  t.pattern = "spec/isodoc/**/*_spec.rb"
  t.exclude_pattern = "spec/isodoc/jis/docx/**/*_spec.rb"
end

RSpec::Core::RakeTask.new(:spec_rest) do |t|
  t.pattern = "spec/**/*_spec.rb"
  t.exclude_pattern = "spec/isodoc/**/*_spec.rb"
end

# The DOCX adapter/render specs exhaust the Windows runners' memory even in
# their own process (metanorma-jis#584: the same specs peak under 1 GB on
# macOS/Linux); they are skipped on Windows until that is fixed.
on_windows = RUBY_PLATFORM.match?(/mswin|mingw|cygwin/)
spec_tasks = %i[spec_isodoc spec_rest]
spec_tasks.unshift(:spec_docx) unless on_windows
task spec: spec_tasks

task default: :spec
