# frozen_string_literal: true

require_relative 'helper'

# Configuration: loading it, and asking it questions about files.
#
#   bundle exec rake 'benchmark[config]'

run_benchmarks do |x|
  project_config = File.join(BenchmarkHelper::PROJECT, '.rubocop.yml')
  files = Array.new(10) { |i| File.join(BenchmarkHelper::PROJECT, "app/group#{i}/file.rb") }
  config = BenchmarkHelper.config
  directory = BenchmarkHelper.project(300)
  store = RuboCop::ConfigStore.new
  store.options_config = File.join(directory, '.rubocop.yml')

  # What each run starts with: RuboCop's default configuration, of every cop.
  x.report('config: load the default configuration') do
    RuboCop::ConfigLoader.default_configuration = nil
    RuboCop::ConfigLoader.default_configuration
  end

  # A project's, which inherits from a todo file, and merges with the default.
  x.report('config: load a project configuration') do
    RuboCop::ConfigLoader.configuration_from_file(project_config)
  end

  # The configuration for each file of a run, found from the file's directory:
  # a store loads a directory's configuration the first time it's asked.
  x.report('config: find the configurations of files in ten directories') do
    new_store = RuboCop::ConfigStore.new
    files.each { |file| new_store.for_file(file) }
  end

  x.report('config: ask whether a file is excluded') do
    files.each do |file|
      config.file_to_exclude?(file)
    end
  end

  x.report('config: find the files to inspect') do
    RuboCop::TargetFinder.new(store).find([directory], :all_file_types)
  end
end
