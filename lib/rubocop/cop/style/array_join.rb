# frozen_string_literal: true

module RuboCop
  module Cop
    module Style
      # Checks for uses of `*` as a substitute for `Array#join`.
      # Using `join` is clearer about intent and more readable than
      # overloading the `*` operator for string conversion.
      #
      # Not all cases can be reliably checked, due to Ruby's dynamic
      # types, so we consider only cases when the first argument is an
      # array literal or the second is a string literal.
      #
      # @example
      #
      #   # bad
      #   %w(foo bar baz) * ","
      #
      #   # good
      #   %w(foo bar baz).join(",")
      #
      class ArrayJoin < Base
        extend AutoCorrector

        MSG = 'Favor `Array#join` over `Array#*`.'
        RESTRICT_ON_SEND = %i[*].freeze

        # @!method join_candidate?(node)
        def_node_matcher :join_candidate?, '(send $array :* $str)'

        def on_send(node)
          return unless (array, join_arg = join_candidate?(node))

          selector = node.loc.selector
          add_offense(selector) do |corrector|
            if node.loc.dot
              corrector.replace(selector, 'join')
            else
              corrector.replace(infix_range(selector, array, join_arg), '.join(')
              corrector.insert_after(join_arg, ')')
            end
          end
        end

        private

        def infix_range(selector, array, join_arg)
          left = array.last_line == selector.line ? array.source_range.end : selector
          right = join_arg.first_line == selector.line ? join_arg.source_range.begin : selector
          left.join(right)
        end
      end
    end
  end
end
