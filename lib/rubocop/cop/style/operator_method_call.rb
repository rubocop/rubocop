# frozen_string_literal: true

module RuboCop
  module Cop
    module Style
      # Checks for redundant dot before operator method call.
      # The target operator methods are `|`, `^`, `&`, ``<=>``, `==`, `===`, `=~`, `>`, `>=`, `<`,
      # ``<=``, `<<`, `>>`, `+`, `-`, `*`, `/`, `%`, `**`, `!=`, and `!~`.
      #
      # `!` and `~` are not targeted because they have no binary operator form,
      # so `foo.! bar` cannot be written as `foo ! bar`, which means `foo(!bar)`.
      #
      # @example
      #
      #   # bad
      #   foo.+ bar
      #   foo.& bar
      #
      #   # good
      #   foo + bar
      #   foo & bar
      #
      class OperatorMethodCall < Base
        extend AutoCorrector

        MSG = 'Redundant dot detected.'
        RESTRICT_ON_SEND = %i[| ^ & <=> == === =~ > >= < <= << >> + - * / % ** != !~].freeze
        INVALID_SYNTAX_ARG_TYPES = %i[
          splat kwsplat forwarded_args forwarded_restarg forwarded_kwrestarg block_pass
        ].freeze
        OPERATOR_PRECEDENCE = {
          :** => 8,
          :* => 7, :/ => 7, :% => 7,
          :+ => 6, :- => 6,
          :<< => 5, :>> => 5,
          :& => 4,
          :| => 3, :^ => 3,
          :> => 2, :>= => 2, :< => 2, :<= => 2,
          :<=> => 1, :== => 1, :=== => 1, :!= => 1, :=~ => 1, :!~ => 1
        }.freeze

        def self.autocorrect_incompatible_with
          [Style::RedundantParentheses, Style::TrailingCommaInArguments]
        end

        def on_send(node)
          return unless target_operator_method_call?(node)

          dot = node.loc.dot
          rhs = node.first_argument

          add_offense(dot) do |corrector|
            remove_trailing_comma(corrector, node)
            wrap_in_parentheses_if_chained(corrector, node, rhs)
            wrap_rhs_in_parentheses_if_needed(corrector, node, rhs)
            corrector.replace(dot, ' ')

            selector = node.loc.selector
            corrector.insert_after(selector, ' ') if insert_space_after?(node)
          end
        end

        private

        def target_operator_method_call?(node)
          return false unless operator_send_with_dot?(node)
          return false if node.receiver.const_type? || !node.arguments.one? || node.block_literal?
          return false unless (rhs = node.first_argument)

          !method_call_with_parenthesized_arg?(rhs) && !invalid_syntax_argument?(rhs)
        end

        def operator_send_with_dot?(node)
          node.send_type? && node.loc.dot && RESTRICT_ON_SEND.include?(node.method_name) &&
            node.receiver.last_line == node.loc.selector.line
        end

        # Checks for an acceptable case of `foo.+(bar).baz`.
        def method_call_with_parenthesized_arg?(argument)
          return false unless argument.parent.parent&.send_type?

          argument.children.first && argument.parent.parenthesized?
        end

        def invalid_syntax_argument?(argument)
          # `foo.+(bar: 1)` can't be written as `foo + (bar: 1)` or `foo + bar: 1`.
          return true if argument.hash_type? && !argument.braces?

          type = argument.hash_type? ? argument.children.first&.type : argument.type

          INVALID_SYNTAX_ARG_TYPES.include?(type)
        end

        def remove_trailing_comma(corrector, node)
          return unless node.parenthesized?

          comma = processed_source.tokens_within(node).find do |token|
            token.begin_pos >= node.last_argument.source_range.end_pos && !token.comment?
          end
          corrector.remove(comma.pos) if comma&.comma?
        end

        def wrap_in_parentheses_if_chained(corrector, node, rhs)
          return unless chained?(node)

          if node.parenthesized?
            unless require_parentheses_for_rhs?(node, rhs)
              ParenthesesCorrector.correct(corrector, node)
            end
            corrector.insert_after(node.loc.selector, ' ')
          end
          corrector.wrap(node, '(', ')')
        end

        def wrap_rhs_in_parentheses_if_needed(corrector, node, rhs)
          return if node.parenthesized? || !require_parentheses_for_rhs?(node, rhs)

          corrector.wrap(rhs, '(', ')')
        end

        def require_parentheses_for_rhs?(node, rhs)
          return false if rhs.begin_type?
          return true if low_precedence_rhs?(rhs)
          return false unless rhs.type?(:call, :super, :yield)

          return lower_or_equal_precedence_operator?(node, rhs) if binary_operator_without_dot?(rhs)

          unparenthesized_call_argument?(rhs)
        end

        def low_precedence_rhs?(rhs)
          rhs.assignment? ||
            rhs.type?(:and, :or, :range, :rescue) ||
            (rhs.if_type? && (rhs.ternary? || rhs.modifier_form?)) ||
            (rhs.defined_type? && !rhs.parenthesized?)
        end

        def binary_operator_without_dot?(rhs)
          rhs.send_type? && !rhs.loc.dot &&
            OPERATOR_PRECEDENCE.key?(rhs.method_name) && rhs.arguments.one?
        end

        def lower_or_equal_precedence_operator?(node, rhs)
          rhs_prec = OPERATOR_PRECEDENCE[rhs.method_name]
          node_prec = OPERATOR_PRECEDENCE[node.method_name]
          return rhs_prec < node_prec if node.method?(:**)

          rhs_prec <= node_prec
        end

        def unparenthesized_call_argument?(rhs)
          return false if rhs.parenthesized?

          rhs.arguments? &&
            !(rhs.call_type? && rhs.method?(:[])) &&
            !target_operator_method_call?(rhs)
        end

        def insert_space_after?(node)
          rhs = node.first_argument
          selector = node.loc.selector

          return true if selector.end_pos == rhs.source_range.begin_pos
          return false if chained?(node) # if chained, a space is already added

          # Without a space, `foo +(bar)` is parsed as `foo(+(bar))` and `foo /(bar)` starts
          # a regexp literal.
          node.parenthesized?
        end

        def chained?(node)
          parent = node.parent
          return false unless parent&.call_type?

          return true unless parent.first_argument.equal?(node)

          parent.binary_operation? && !parent.method?(:[])
        end
      end
    end
  end
end
