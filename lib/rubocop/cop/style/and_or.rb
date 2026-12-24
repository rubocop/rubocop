# frozen_string_literal: true

module RuboCop
  module Cop
    module Style
      # Checks for uses of `and` and `or`, and suggests using `&&` and
      # `||` instead. It can be configured to check only in conditions or in
      # all contexts.
      #
      # @safety
      #   Autocorrection is unsafe because there is a different operator precedence
      #   between logical operators (`&&` and `||`) and semantic operators (`and` and `or`),
      #   and that might change the behavior.
      #
      # @example EnforcedStyle: conditionals (default)
      #   # bad
      #   if foo and bar
      #   end
      #
      #   # good
      #   foo.save && return
      #
      #   # good
      #   foo.save and return
      #
      #   # good
      #   if foo && bar
      #   end
      #
      # @example EnforcedStyle: always
      #   # bad
      #   foo.save and return
      #
      #   # bad
      #   if foo and bar
      #   end
      #
      #   # good
      #   foo.save && return
      #
      #   # good
      #   if foo && bar
      #   end
      class AndOr < Base
        include ConfigurableEnforcedStyle
        include RangeHelp
        extend AutoCorrector

        MSG = 'Use `%<prefer>s` instead of `%<current>s`.'
        TYPES_REQUIRING_PARENTHESES = %i[
          return next break yield any_match_pattern range iflipflop eflipflop defined?
        ].freeze

        def self.autocorrect_incompatible_with
          [Style::MethodCallWithArgsParentheses, Style::ReturnNil, Style::ReturnNilInPredicateMethodDefinition]
        end

        def on_and(node)
          process_logical_operator(node) if style == :always
        end
        alias on_or on_and

        def on_if(node)
          on_conditionals(node) if style == :conditionals
        end
        alias on_while      on_if
        alias on_while_post on_if
        alias on_until      on_if
        alias on_until_post on_if

        private

        def process_logical_operator(node)
          return if node.logical_operator?

          message = message(node)
          add_offense(node.loc.operator, message: message) do |corrector|
            node.each_child_node { |expr| correct_operand(expr, corrector) }

            corrector.replace(node.loc.operator, node.alternate_operator)

            keep_operator_precedence(corrector, node)
          end
        end

        def correct_operand(expr, corrector)
          expr = expr.send_node if expr.any_block_type?

          if expr.type?(:call, :super)
            correct_send(expr, corrector)
          elsif wrap_in_parentheses?(expr)
            correct_other(expr, corrector)
          end
        end

        # These bind looser than `&&` and `||`, or can't be their operands at all.
        def wrap_in_parentheses?(node)
          node.type?(*TYPES_REQUIRING_PARENTHESES) ||
            node.assignment? || (node.if_type? && node.ternary?)
        end

        def on_conditionals(node)
          node.condition.each_node(*AST::Node::OPERATOR_KEYWORDS) do |operator|
            process_logical_operator(operator)
          end
        end

        def message(node)
          format(MSG, prefer: node.alternate_operator, current: node.operator)
        end

        def correct_send(node, corrector)
          return correct_not(node, node.receiver, corrector) if node.method?(:!)
          return correct_setter(node, corrector) if node.setter_method?
          return correct_other(node.block_node || node, corrector) if wrap_whole_call?(node)

          correct_block_receiver(node, corrector)
          return unless correctable_send?(node)

          whitespace_before_arg_range = whitespace_before_arg(node)
          corrector.remove(whitespace_before_arg_range)
          corrector.insert_before(whitespace_before_arg_range, '(')
          corrector.insert_after(node.last_argument, ')')
        end

        def correct_setter(node, corrector)
          corrector.insert_before(node.receiver, '(')
          corrector.insert_after(node.last_argument, ')')
        end

        # ! is a special case:
        # 'x and !obj.method arg' can be autocorrected if we
        # recurse down a level and add parens to 'obj.method arg'
        # however, 'not x' also parses as (send x :!)
        def correct_not(node, receiver, corrector)
          if node.prefix_bang?
            receiver = receiver.send_node if receiver.any_block_type?
            return unless receiver.type?(:call, :super)

            correct_send(receiver, corrector)
          elsif node.prefix_not?
            correct_other(node, corrector)
          else
            raise 'unrecognized unary negation operator'
          end
        end

        def correct_other(node, corrector)
          return if node.parenthesized_call?
          return if node.children.empty? && node.equal?(node.parent.children.last)

          corrector.wrap(node, '(', ')')
        end

        def wrap_whole_call?(node)
          return true if node.comparison_method?
          return false if node.method?(:[])

          node.dot? && node.operator_method?
        end

        def keep_operator_precedence(corrector, node)
          if node.or_type? && node.parent&.and_type?
            corrector.wrap(node, '(', ')')
          elsif node.and_type? && node.rhs.or_type?
            corrector.wrap(node.rhs, '(', ')')
          end
        end

        # A method chained onto a `do` block, as in `bar baz do ... end.qux`,
        # still needs parentheses around the arguments of the call that takes the block.
        def correct_block_receiver(node, corrector)
          receiver = node.receiver
          receiver = receiver.receiver while receiver&.call_type?
          correct_operand(receiver, corrector) if receiver&.any_block_type?
        end

        def correctable_send?(node)
          # Operator syntax such as `a + b` or `a[b]` already binds tighter than `&&` and `||`.
          return false if node.operator_method? && !node.loc.dot

          !node.parenthesized? && node.arguments?
        end

        def whitespace_before_arg(node)
          begin_paren = node.selector.end_pos
          end_paren = begin_paren
          # Increment position of parenthesis, unless message is a predicate
          # method followed by a non-whitespace char (e.g. is_a?String).
          end_paren += 1 unless /\?\S/.match?(node.source)
          range_between(begin_paren, end_paren)
        end
      end
    end
  end
end
