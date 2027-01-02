# frozen_string_literal: true

require_relative 'helper'

# A team of cops inspecting a file, as the runner does for every file: parsing
# it, then investigating it with the cops that a project's configuration
# enables. Each iteration inspects a file that hasn't been parsed, so these
# include the parse time that parse.rb reports on its own.
#
#   bundle exec rake 'benchmark[inspect]'

def inspect_file(team, source)
  team.investigate(BenchmarkHelper.processed_source(source))
end

run_benchmarks do |x|
  small = BenchmarkHelper.small
  typical = BenchmarkHelper.typical
  large = BenchmarkHelper.large
  table = BenchmarkHelper.table
  all = BenchmarkHelper.team

  x.report('inspect: all cops on a small file') { inspect_file(all, small) }
  x.report('inspect: all cops on a typical file') { inspect_file(all, typical) }
  x.report('inspect: all cops on a large file') { inspect_file(all, large) }
  x.report('inspect: all cops on a large literal') { inspect_file(all, table) }

  # One department at a time, to see which one a change touches.
  %i[Layout Lint Metrics Naming Security Style].each do |department|
    team = BenchmarkHelper.team(department)
    x.report("inspect: #{department} cops on a large file") { inspect_file(team, large) }
  end

  # Building the cops for a file: which are enabled, and their configuration.
  x.report('inspect: build a team of all cops') { BenchmarkHelper.team }
end
