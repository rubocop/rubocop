# frozen_string_literal: true

module RuboCop
  module Cop
    module Lint
      # Checks for `rescue` blocks targeting the `Exception` class.
      #
      # `Exception` is the root of Ruby's exception hierarchy, so rescuing it also catches
      # exceptions that application code is not meant to handle, such as `SignalException`
      # (including `Interrupt`, raised by Ctrl-C), `SystemExit` (raised by `exit`), `NoMemoryError`
      # and `ScriptError` (including `LoadError` and `SyntaxError`). Rescuing them can make a
      # program hard to stop and hide failures. Rescue `StandardError`, as a bare `rescue` does,
      # or a more specific class instead.
      #
      # A `rescue` body that re-raises with an unconditional `raise` or `fail` at its top level
      # is allowed, since the exception still reaches the caller, unless an earlier statement can
      # leave the body with `return`, `next`, `break` or `throw`.
      #
      # @example
      #
      #   # bad
      #   begin
      #     do_something
      #   rescue Exception
      #     handle_exception
      #   end
      #
      #   # bad - the exception is swallowed when `condition` is falsey
      #   begin
      #     do_something
      #   rescue Exception
      #     handle_exception
      #     raise if condition
      #   end
      #
      #   # good
      #   begin
      #     do_something
      #   rescue ArgumentError
      #     handle_exception
      #   end
      #
      #   # good - the exception is re-raised
      #   begin
      #     do_something
      #   rescue Exception
      #     handle_exception
      #     raise
      #   end
      class RescueException < Base
        MSG = 'Avoid rescuing the `Exception` class. Perhaps you meant to rescue `StandardError`?'
        LOOP_TYPES = %i[while until while_post until_post for].freeze

        # @!method re_raise?(node)
        def_node_matcher :re_raise?, <<~PATTERN
          (send nil? {:raise :fail} ...)
        PATTERN

        # @!method throw?(node)
        def_node_matcher :throw?, <<~PATTERN
          (send nil? :throw ...)
        PATTERN

        def on_resbody(node)
          return unless node.exceptions.any? { |exception| targets_exception?(exception) }
          return if re_raised?(node.body)

          add_offense(node)
        end

        private

        def targets_exception?(rescue_arg_node)
          rescue_arg_node.const_name == 'Exception'
        end

        def re_raised?(body)
          return false unless body

          statements = body.begin_type? ? body.children : [body]
          statements.each do |statement|
            return true if re_raise?(statement)
            return false if leaves_body?(statement)
          end

          false
        end

        def leaves_body?(statement)
          statement.each_node(:return, :next, :break, :send).any? do |node|
            next false if node.send_type? && !throw?(node)

            statement_scopes(node, statement).none? { |scope| confines?(scope, node) }
          end
        end

        def statement_scopes(node, statement)
          node.each_ancestor.take_while { |ancestor| !ancestor.equal?(statement.parent) }
        end

        def confines?(scope, exit_node)
          return true if scope.any_def_type?
          return false if exit_node.send_type?
          return scope.any_block_type? && scope.lambda? if exit_node.return_type?

          scope.type?(:any_block, *LOOP_TYPES)
        end
      end
    end
  end
end
