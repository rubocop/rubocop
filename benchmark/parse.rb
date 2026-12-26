# frozen_string_literal: true

require_relative 'helper'

# Parsing a file into a ProcessedSource: the AST, the tokens, and the
# comments, which every cop's investigation starts from.
#
#   bundle exec rake 'benchmark[parse]'

run_benchmarks do |x|
  small = BenchmarkHelper.small
  typical = BenchmarkHelper.typical
  large = BenchmarkHelper.large
  table = BenchmarkHelper.table

  x.report('parse: a small file') { BenchmarkHelper.processed_source(small).ast }
  x.report('parse: a typical file') { BenchmarkHelper.processed_source(typical).ast }
  x.report('parse: tokens of a typical file') { BenchmarkHelper.processed_source(typical).tokens }
  x.report('parse: a large file') { BenchmarkHelper.processed_source(large).ast }
  x.report('parse: a large literal') { BenchmarkHelper.processed_source(table).ast }
end
