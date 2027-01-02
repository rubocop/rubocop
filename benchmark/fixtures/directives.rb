# frozen_string_literal: true

# rubocop:disable Style/Documentation
class Directives
  def one # rubocop:disable Metrics/MethodLength
    1
  end

  # rubocop:disable Layout/LineLength, Style/GuardClause
  def two(value)
    if value
      value.to_s + 'a very long string literal that is here to make the line a little longer than expected ok'
    end
  end
  # rubocop:enable Layout/LineLength, Style/GuardClause

  # rubocop:todo Naming/MethodParameterName
  def three(a, b)
    a + b
  end
  # rubocop:enable Naming/MethodParameterName

  def four
    x = 1 # rubocop:disable Lint/UselessAssignment
    nil
  end
end
# rubocop:enable Style/Documentation
