# frozen_string_literal: true

require_relative 'helper'

# The `# rubocop:disable` comments of a file, which a team asks about for
# every offense and every cop.
#
#   bundle exec rake 'benchmark[comment_config]'

run_benchmarks do |x|
  source = BenchmarkHelper.processed_source(BenchmarkHelper.fixture('directives.rb'))
  source.ast
  names = %w[Layout/LineLength Style/GuardClause Metrics/MethodLength Naming/MethodParameterName
             Lint/UselessAssignment]
  lines = (1..source.lines.size).to_a

  x.report('comment config: parse the directives of a file') do
    RuboCop::CommentConfig.new(source).cop_enabled_at_line?('Layout/LineLength', 12)
  end

  x.report('comment config: ask about every cop and line') do
    comment_config = RuboCop::CommentConfig.new(source)
    names.each { |name| lines.each { |line| comment_config.cop_enabled_at_line?(name, line) } }
  end

  x.report('comment config: extra enabled comments') do
    RuboCop::CommentConfig.new(source).extra_enabled_comments
  end
end
