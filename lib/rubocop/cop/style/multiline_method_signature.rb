# frozen_string_literal: true

module RuboCop
  module Cop
    module Style
      # Checks for method signatures that span multiple lines.
      #
      # @example
      #
      #   # good
      #
      #   def foo(bar, baz)
      #   end
      #
      #   # bad
      #
      #   def foo(bar,
      #           baz)
      #   end
      #
      class MultilineMethodSignature < Base
        include RangeHelp
        extend AutoCorrector

        MSG = 'Avoid multi-line method signatures.'

        def self.autocorrect_incompatible_with
          [Layout::ClosingParenthesisIndentation]
        end

        def on_def(node)
          return unless node.arguments?
          return if opening_line(node) == closing_line(node)
          return if node.arguments.any?(&:multiline?)
          return if correction_exceeds_max_line_length?(node)
          return unless (begin_of_arguments = node.arguments.loc.begin)

          add_offense(node) do |corrector|
            autocorrect(corrector, node, begin_of_arguments)
          end
        end
        alias on_defs on_def

        private

        # rubocop:disable-next Metrics/AbcSize
        def autocorrect(corrector, node, begin_of_arguments)
          arguments = node.arguments
          joined_arguments = arguments.map(&:source).join(', ')

          if last_line_source_of_arguments(arguments).start_with?(')')
            remove_line_break_before_closing_parenthesis(corrector, arguments)
          end

          arguments_range = range_with_surrounding_space(arguments_range(node), side: :left)
          # If the method name isn't on the same line as `def`, pull the name and
          # the opening parenthesis up next to `def` so the collapsed signature
          # stays on a single line and remains valid Ruby.
          if arguments_range.first_line != opening_line(node)
            prefix_range = range_between(node.loc.keyword.end_pos, begin_of_arguments.begin_pos)
            corrector.replace(prefix_range, " #{prefix_range.source.strip}")
          end

          corrector.remove(arguments_range)
          corrector.insert_after(begin_of_arguments, joined_arguments)
        end

        def last_line_source_of_arguments(arguments)
          processed_source[arguments.last_line - 1].strip
        end

        def remove_line_break_before_closing_parenthesis(corrector, arguments)
          closing_parenthesis = arguments.loc.end
          closing_line = processed_source.buffer.line_range(closing_parenthesis.line)
          end_of_last_argument = arguments.last.source_range.end

          corrector.remove(end_of_last_argument.join(closing_parenthesis.begin))
          corrector.insert_after(closing_line.end, text_between(end_of_last_argument, closing_line))
        end

        def text_between(range, line_range)
          range.join(line_range.begin).source.delete_suffix("\n")
        end

        def opening_line(node)
          node.first_line
        end

        def closing_line(node)
          node.arguments.last_line
        end

        def correction_exceeds_max_line_length?(node)
          return false unless max_line_length

          node.source_range.column + definition_width(node) > max_line_length
        end

        def definition_width(node)
          # Measure the collapsed single-line width the autocorrect would
          # produce, not the multi-line source length, so a signature that
          # would fit on one line is not skipped.
          signature = node.source_range.begin.join(node.arguments.source_range.end).source

          signature.gsub(/\s+/, ' ').length
        end
      end
    end
  end
end
