# frozen_string_literal: true

module RuboCop
  module Cop
    module Layout
      # Enforces empty line after multiline condition.
      #
      # @example
      #   # bad
      #   if multiline &&
      #     condition
      #     do_something
      #   end
      #
      #   # good
      #   if multiline &&
      #     condition
      #
      #     do_something
      #   end
      #
      #   # bad
      #   case x
      #   when foo,
      #     bar
      #     do_something
      #   end
      #
      #   # good
      #   case x
      #   when foo,
      #     bar
      #
      #     do_something
      #   end
      #
      #   # bad
      #   begin
      #     do_something
      #   rescue FooError,
      #     BarError
      #     handle_error
      #   end
      #
      #   # good
      #   begin
      #     do_something
      #   rescue FooError,
      #     BarError
      #
      #     handle_error
      #   end
      #
      class EmptyLineAfterMultilineCondition < Base
        include RangeHelp
        extend AutoCorrector

        MSG = 'Use empty line after multiline condition.'

        def on_if(node)
          return if node.ternary?

          if node.modifier_form?
            check_condition(node.condition, node.right_sibling) if followed_by_statement?(node)
          else
            check_condition(node.condition, node.if_branch)
          end
        end

        def on_while(node)
          return if node.modifier_form? && !followed_by_statement?(node)

          check_condition(node.condition, node.modifier_form? ? node.right_sibling : node.body)
        end
        alias on_until on_while

        def on_while_post(node)
          return unless followed_by_statement?(node)

          check_condition(node.condition, node.right_sibling)
        end
        alias on_until_post on_while_post

        def on_case(node)
          node.when_branches.each do |when_node|
            last_condition = when_node.conditions.last

            next if !multiline_when_condition?(when_node) ||
                    next_line_empty?(last_condition.last_line) ||
                    body_on_line?(when_node.body, last_condition.last_line)

            add_offense(when_node, &autocorrect(last_condition))
          end
        end

        def on_rescue(node)
          node.resbody_branches.each do |resbody|
            rescued_exceptions = resbody.exceptions
            next unless multiline_rescue_exceptions?(rescued_exceptions)

            last_exception = rescued_exceptions.last
            next if next_line_empty?(last_exception.last_line) ||
                    empty_rescue_body?(resbody.body, last_exception.last_line) ||
                    body_on_line?(resbody.body, last_exception.last_line)

            add_offense(resbody, &autocorrect(last_exception))
          end
        end

        private

        def followed_by_statement?(node)
          node.parent&.type?(:begin, :kwbegin) && node.right_sibling
        end

        def check_condition(condition, following_node)
          return unless condition.multiline?
          return if next_line_empty?(condition.last_line)
          return if body_on_line?(following_node, condition.last_line)

          add_offense(condition, &autocorrect(condition))
        end

        def next_line_empty?(line)
          processed_source[line].blank?
        end

        def body_on_line?(body, line)
          body&.first_line == line
        end

        def multiline_when_condition?(when_node)
          when_node.conditions.first.first_line != when_node.conditions.last.last_line
        end

        def multiline_rescue_exceptions?(exception_nodes)
          return false if exception_nodes.size <= 1

          first, *_rest, last = *exception_nodes
          first.first_line != last.last_line
        end

        def empty_rescue_body?(body, line)
          !body && !processed_source.line_with_comment?(line + 1)
        end

        def autocorrect(node)
          lambda do |corrector|
            range = range_by_whole_lines(node.source_range)
            corrector.insert_after(range, "\n")
          end
        end
      end
    end
  end
end
