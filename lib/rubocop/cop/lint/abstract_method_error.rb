# frozen_string_literal: true

module RuboCop
  module Cop
    module Lint
      # Checks for abstract methods that raise `NotImplementedError`
      # instead of `AbstractMethodError`, which was added in Ruby 4.1.
      #
      # `NotImplementedError` is meant for features that are not supported on
      # the current platform, such as `fork` on Windows. `AbstractMethodError` is meant for
      # methods that a subclass is expected to implement.
      #
      # Only methods whose body consists solely of raising `NotImplementedError` are checked.
      # Raising it conditionally is not checked because `AbstractMethodError` is not always
      # the right replacement. It can be a correct report of an unsupported feature,
      # and `ArgumentError` is more appropriate for rejecting an unsupported argument.
      #
      # This cop is disabled by default because a method that is correctly defined to report
      # an unsupported feature can look exactly the same as an abstract method. Users who use
      # `NotImplementedError` as intended should not be notified of false positives.
      #
      # @safety
      #   This cop is unsafe because it cannot tell an abstract method from a method that
      #   reports an unsupported feature. In addition, autocorrection changes the exception
      #   class being raised, so it is no longer rescued by `rescue NotImplementedError`.
      #
      # @example
      #   # bad
      #   def do_something
      #     raise NotImplementedError
      #   end
      #
      #   # good
      #   def do_something
      #     raise AbstractMethodError
      #   end
      #
      #   # good - the feature is not supported on some platforms
      #   def do_something
      #     raise NotImplementedError unless Process.respond_to?(:fork)
      #
      #     fork { run }
      #   end
      #
      class AbstractMethodError < Base
        extend AutoCorrector
        extend TargetRubyVersion

        MSG = 'Use `AbstractMethodError` instead of `NotImplementedError` for abstract methods.'

        minimum_target_ruby_version 4.1

        # @!method not_implemented_error_in_abstract_method(node)
        def_node_matcher :not_implemented_error_in_abstract_method, <<~PATTERN
          (any_def ...
            (send nil? {:raise :fail}
              {
                $(const {nil? cbase} :NotImplementedError)
                (call $(const {nil? cbase} :NotImplementedError) :new ...)
              } ...))
        PATTERN

        def on_def(node)
          not_implemented_error_in_abstract_method(node) do |exception_class|
            add_offense(exception_class) do |corrector|
              corrector.replace(exception_class.loc.name, 'AbstractMethodError')
            end
          end
        end
        alias on_defs on_def
      end
    end
  end
end
