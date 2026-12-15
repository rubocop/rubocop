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

        def self.autocorrect_incompatible_with
          [Style::TrailingCommaInArguments]
        end

        # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity
        def on_send(node)
          return unless (dot = node.loc.dot)
          return if node.receiver.last_line != node.loc.selector.line
          return if node.receiver.const_type? || !node.arguments.one? || node.block_literal?

          return unless (rhs = node.first_argument)
          return if method_call_with_parenthesized_arg?(rhs)
          return if invalid_syntax_argument?(rhs)

          add_offense(dot) do |corrector|
            remove_trailing_comma(corrector, node)
            wrap_in_parentheses_if_chained(corrector, node)
            corrector.replace(dot, ' ')

            selector = node.loc.selector
            corrector.insert_after(selector, ' ') if insert_space_after?(node)
          end
        end

        private

        # Checks for an acceptable case of `foo.+(bar).baz`.
        def method_call_with_parenthesized_arg?(argument)
          return false unless argument.parent.parent&.send_type?

          argument.children.first && argument.parent.parenthesized?
        end

        def invalid_syntax_argument?(argument)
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

        def wrap_in_parentheses_if_chained(corrector, node)
          return unless chained?(node)

          if node.parenthesized?
            ParenthesesCorrector.correct(corrector, node)
            corrector.insert_after(node.loc.selector, ' ')
          end
          corrector.wrap(node, '(', ')')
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
