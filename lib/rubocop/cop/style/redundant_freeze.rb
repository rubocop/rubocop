# frozen_string_literal: true

module RuboCop
  module Cop
    module Style
      # Checks for uses of `Object#freeze` on immutable objects.
      #
      # NOTE: `Regexp` and `Range` literals are frozen objects since Ruby 3.0.
      #
      # NOTE: From Ruby 3.0, this cop allows explicit freezing of interpolated
      # string literals when `# frozen-string-literal: true` is used.
      #
      # @example
      #   # bad
      #   CONST = 1.freeze
      #
      #   # good
      #   CONST = 1
      class RedundantFreeze < Base
        extend AutoCorrector
        include FrozenStringLiteral
        include RangeHelp
        include ReparsedEquivalence

        MSG = 'Do not freeze immutable objects, as freezing them has no effect.'
        RESTRICT_ON_SEND = %i[freeze].freeze

        def on_send(node)
          return if node.arguments?
          return unless (receiver = node.receiver)
          return unless immutable_literal?(receiver) ||
                        operation_produces_immutable_object?(receiver)

          add_offense(node) do |corrector|
            next if node.block_literal?

            range = freeze_removal_range(node)
            corrector.remove(range) if range
          end
        end

        private

        def freeze_removal_range(node)
          range = node.receiver.source_range.end.join(node.source_range.end)
          return range unless contains_comment_or_heredoc?(range)

          range = node.loc.dot.join(node.source_range.end)
          return if contains_comment_or_heredoc?(range)

          return range_by_whole_lines(range, include_final_newline: true) if on_own_lines?(range)

          range if correction_parses?(range)
        end

        def on_own_lines?(range)
          begins_its_line?(range) && range.end.source_line[range.last_column..].strip.empty?
        end

        def apply_reparse_correction(corrector, range)
          corrector.remove(range)
        end

        def contains_comment_or_heredoc?(range)
          return false if range.single_line?

          processed_source.tokens_within(range).any? do |token|
            token.comment? || token.type == :tSTRING_END
          end
        end

        def immutable_literal?(node)
          node = strip_parenthesis(node)

          return true if node.immutable_literal?
          return true if frozen_string_literal?(node)

          target_ruby_version >= 3.0 && node.type?(:regexp, :range)
        end

        def strip_parenthesis(node)
          if node.begin_type? && node.children.first
            node.children.first
          else
            node
          end
        end

        # @!method operation_produces_immutable_object?(node)
        def_node_matcher :operation_produces_immutable_object?, <<~PATTERN
          {
            (begin (send {float int} {:+ :- :* :** :/ :% :<<} _))
            (begin (send #numeric_operation? {:+ :- :* :** :/ :%} {float int}))
            (begin (send _ {:== :=== :!= :<= :>= :< :>} _))
            (send _ {:count :length :size} ...)
            (any_block (send _ {:count :length :size} ...) ...)
          }
        PATTERN

        # @!method numeric_operation?(node)
        def_node_matcher :numeric_operation?, <<~PATTERN
          {
            float int
            (begin #numeric_operation?)
            (send #numeric_operation? {:+ :- :* :** :/ :%} #numeric_operation?)
          }
        PATTERN
      end
    end
  end
end
