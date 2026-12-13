# frozen_string_literal: true

module RuboCop
  module Cop
    module Style
      # Identifies usages of `arr[0]` and `arr[-1]` and suggests to change
      # them to use `arr.first` and `arr.last` instead.
      #
      # The cop is disabled by default due to safety concerns.
      #
      # @safety
      #   This cop is unsafe because `[0]` or `[-1]` can be called on a Hash,
      #   which returns a value for `0` or `-1` key, but changing these to use
      #   `.first` or `.last` will return first/last tuple instead. Also, String
      #   does not implement `first`/`last` methods.
      #
      # @example
      #   # bad
      #   arr[0]
      #   arr[-1]
      #
      #   # good
      #   arr.first
      #   arr.last
      #   arr[0] = 2
      #   arr[0][-2]
      #
      class ArrayFirstLast < Base
        extend AutoCorrector

        MSG = 'Use `%<preferred>s`.'
        RESTRICT_ON_SEND = %i[[]].freeze

        # rubocop:disable-next Metrics/AbcSize
        def on_send(node)
          return unless node.arguments.size == 1 && node.first_argument.int_type?

          value = node.first_argument.value
          return unless [0, -1].include?(value)

          node = innermost_braces_node(node)
          return if node.parent && brace_method?(node.parent)
          return if compound_assignment_target?(node)

          preferred = preferred_name(value)
          offense_range = find_offense_range(node)

          add_offense(offense_range, message: format(MSG, preferred: preferred)) do |corrector|
            autocorrect(corrector, node, offense_range, preferred)
          end
        end
        alias on_csend on_send

        private

        def preferred_name(value)
          value.zero? ? 'first' : 'last'
        end

        def autocorrect(corrector, node, range, preferred)
          return if comment_or_heredoc_in?(range)

          corrector.replace(range, preferred_value(node, preferred))
        end

        def comment_or_heredoc_in?(range)
          return false if range.single_line?

          processed_source.comments.any? { |comment| range.contains?(comment.source_range) } ||
            processed_source.tokens_within(range).any? { |token| token.type == :tSTRING_END }
        end

        def preferred_value(node, value)
          value = ".#{value}" unless node.loc.dot
          value
        end

        def find_offense_range(node)
          if node.loc.dot
            node.loc.selector.join(node.source_range.end)
          else
            node.loc.selector
          end
        end

        def innermost_braces_node(node)
          node = node.receiver while node.receiver.send_type? && node.receiver.method?(:[])
          node
        end

        def brace_method?(node)
          node.send_type? && (node.method?(:[]) || node.method?(:[]=))
        end

        # `arr[0] += 1` etc. would autocorrect to `arr.first += 1`, which calls the
        # nonexistent `first=`/`last=` setter and raises `NoMethodError`.
        def compound_assignment_target?(node)
          node.parent&.type?(:op_asgn, :or_asgn, :and_asgn) && node.parent.children.first == node
        end
      end
    end
  end
end
