# frozen_string_literal: true

unless defined?(AbstractMethodError)
  # Polyfill for the `AbstractMethodError` class built into Ruby 4.1+.
  # It is only for RuboCop's own abstract methods, so don't rely on it from other code.
  # It can be removed once RuboCop requires Ruby 4.1 or later to run.
  #
  # @api private
  class AbstractMethodError < ScriptError
  end
end
