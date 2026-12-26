# frozen_string_literal: true

require_relative 'helper'

# The command line in process, as a run, or an editor, uses it: finding
# files, their configuration, and the cops, then reporting.
#
#   bundle exec rake 'benchmark[cli]'

run_benchmarks(time: 5, warmup: 2) do |x|
  directory = BenchmarkHelper.project(40)
  cache = BenchmarkHelper.temporary_directory
  typical = BenchmarkHelper.typical
  BenchmarkHelper.cli('--cache', 'true', '--cache-root', cache, '--format', 'quiet', directory)

  x.report('cli: inspect a project of 40 files without the cache') do
    BenchmarkHelper.cli('--cache', 'false', '--format', 'quiet', directory)
  end

  x.report('cli: inspect a project of 40 files with a warm cache') do
    BenchmarkHelper.cli('--cache', 'true', '--cache-root', cache, '--format', 'quiet', directory)
  end

  # Each iteration corrects a project that it hasn't corrected before, which
  # it writes in a directory of its own: the time includes writing the files.
  x.report('cli: inspect a project of 10 files and autocorrect it') do
    project = BenchmarkHelper.project(10)
    BenchmarkHelper.cli('--cache', 'false', '--autocorrect-all', '--format', 'quiet', project)
    FileUtils.rm_rf(project)
  end

  # What an editor does on every keystroke: one file on standard input.
  x.report('cli: inspect a file on standard input') do
    BenchmarkHelper.cli('--stdin', 'example.rb', '--format', 'json', '--cache', 'false',
                        stdin: typical)
  end

  x.report('cli: autocorrect a file on standard input') do
    BenchmarkHelper.cli('--stdin', 'example.rb', '--autocorrect-all', '--format', 'quiet',
                        '--cache', 'false', stdin: typical)
  end
end
