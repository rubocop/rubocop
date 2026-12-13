# frozen_string_literal: true

module RuboCop
  module Cop
    module Lint
      # Checks for literals used as the conditions or as
      # operands in and/or expressions serving as the conditions of
      # if/while/until/case-when/case-in.
      #
      # NOTE: Literals in `case-in` condition where the match variable is used in
      # `in` are accepted as a pattern matching.
      #
      # @example
      #
      #   # bad
      #   if 20
      #     do_something
      #   end
      #
      #   # bad
      #   # We're only interested in the left hand side being a truthy literal,
      #   # because it affects the evaluation of the &&, whereas the right hand
      #   # side will be conditionally executed/called and can be a literal.
      #   if true && some_var
      #     do_something
      #   end
      #
      #   # good
      #   if some_var
      #     do_something
      #   end
      #
      #   # good
      #   # When using a boolean value for an infinite loop.
      #   while true
      #     break if condition
      #   end
      class LiteralAsCondition < Base # rubocop:disable Metrics/ClassLength
        include RangeHelp
        extend AutoCorrector

        MSG = 'Literal `%<literal>s` appeared as a condition.'
        RESTRICT_ON_SEND = [:!].freeze

        def on_and(node)
          return unless node.lhs.truthy_literal?

          add_offense(node.lhs) do |corrector|
            # Don't autocorrect `'foo' && return` because having `return` as
            # the leftmost node can lead to a void value expression syntax error.
            next if void_value_expression?(node.rhs)

            replace_node(corrector, node, node.rhs.source)
          end
        end

        def on_or(node)
          return unless node.lhs.falsey_literal?

          add_offense(node.lhs) do |corrector|
            # Don't autocorrect `'foo' && return` because having `return` as
            # the leftmost node can lead to a void value expression syntax error.
            next if void_value_expression?(node.rhs)

            replace_node(corrector, node, node.rhs.source)
          end
        end

        def on_if(node)
          cond = condition(node)

          return unless cond.falsey_literal? || cond.truthy_literal?

          correct_if_node(node, cond)
        end

        def on_while(node)
          return if node.condition.source == 'true'

          if node.condition.truthy_literal?
            add_offense(node.condition) do |corrector|
              replace_node(corrector, node.condition, 'true')
            end
          elsif node.condition.falsey_literal?
            add_offense(node.condition) do |corrector|
              replace_node(corrector, node, removable?(node) ? '' : 'nil')
            end
          end
        end

        # rubocop:disable-next Metrics/AbcSize
        def on_while_post(node)
          return if node.condition.source == 'true'

          if node.condition.truthy_literal?
            add_offense(node.condition) do |corrector|
              replace_node(corrector, node, node.source.sub(node.condition.source, 'true'))
            end
          elsif node.condition.falsey_literal?
            add_offense(node.condition) do |corrector|
              next if orphans_loop_control_keyword?(node)

              replace_node(corrector, node, node.body.child_nodes.map(&:source).join("\n"))
            end
          end
        end

        def on_until(node)
          return if node.condition.source == 'false'

          if node.condition.falsey_literal?
            add_offense(node.condition) do |corrector|
              replace_node(corrector, node.condition, 'false')
            end
          elsif node.condition.truthy_literal?
            add_offense(node.condition) do |corrector|
              replace_node(corrector, node, removable?(node) ? '' : 'nil')
            end
          end
        end

        # rubocop:disable-next Metrics/AbcSize
        def on_until_post(node)
          return if node.condition.source == 'false'

          if node.condition.falsey_literal?
            add_offense(node.condition) do |corrector|
              replace_node(corrector, node, node.source.sub(node.condition.source, 'false'))
            end
          elsif node.condition.truthy_literal?
            add_offense(node.condition) do |corrector|
              next if orphans_loop_control_keyword?(node)

              replace_node(corrector, node, node.body.child_nodes.map(&:source).join("\n"))
            end
          end
        end

        def on_case(case_node)
          if (cond = case_node.condition)
            return if !cond.falsey_literal? && !cond.truthy_literal?

            check_case(case_node)
          else
            case_node.when_branches.each do |when_node|
              next unless when_node.conditions.all?(&:literal?)

              range = when_conditions_range(when_node)
              message = message(range)

              add_offense(range, message: message)
            end
          end
        end

        def on_case_match(case_match_node)
          if case_match_node.condition
            return if case_match_node.descendants.any?(&:match_var_type?)

            check_case(case_match_node)
          else
            case_match_node.in_pattern_branches.each do |in_pattern_node|
              next unless in_pattern_node.condition.literal?

              add_offense(in_pattern_node)
            end
          end
        end

        def on_send(node)
          return unless node.negation_method?

          check_for_literal(node)
        end

        def message(node)
          format(MSG, literal: node.source)
        end

        private

        # Unwrapping the body of a loop that runs once would leave a `break`,
        # `next` or `redo` that belongs to it outside of any loop.
        def orphans_loop_control_keyword?(node)
          node.body.each_node(:next, :break, :redo).any? do |control|
            inner = control.each_ancestor.take_while { |ancestor| !ancestor.equal?(node) }
            inner.none? { |ancestor| ancestor.any_block_type? || ancestor.loop_keyword? }
          end
        end

        def void_value_expression?(node)
          node = node.children.last while node&.begin_type?

          node&.type?(:return, :break, :next)
        end

        def check_for_literal(node)
          cond = condition(node)
          if cond.literal?
            add_offense(cond)
          else
            check_node(cond)
          end
        end

        def basic_literal?(node)
          if node.array_type?
            primitive_array?(node)
          else
            node.basic_literal?
          end
        end

        def primitive_array?(node)
          node.children.all? { |n| basic_literal?(n) }
        end

        def check_node(node)
          if node.send_type? && node.prefix_bang?
            handle_node(node.receiver)
          elsif node.operator_keyword?
            node.each_child_node { |op| handle_node(op) }
          elsif node.begin_type? && node.children.one?
            handle_node(node.children.first)
          end
        end

        def handle_node(node)
          if node.literal?
            return if node.parent.and_type?

            add_offense(node)
          elsif %i[send and or begin].include?(node.type)
            check_node(node)
          end
        end

        def check_case(case_node)
          condition = case_node.condition

          return if condition.array_type? && !primitive_array?(condition)
          return if condition.dstr_type?

          handle_node(condition)
        end

        def condition(node)
          if node.send_type?
            node.receiver
          else
            node.condition
          end
        end

        def when_conditions_range(when_node)
          range_between(
            when_node.conditions.first.source_range.begin_pos,
            when_node.conditions.last.source_range.end_pos
          )
        end

        def condition_evaluation?(node, cond)
          if node.unless?
            cond.falsey_literal?
          else
            cond.truthy_literal?
          end
        end

        # rubocop:disable-next Metrics/AbcSize, Metrics/MethodLength, Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity
        def correct_if_node(node, cond)
          result = condition_evaluation?(node, cond)

          # When the branch that survives the literal condition is missing,
          # there is no meaningful correction, so no offense is registered.
          surviving_branch = result ? node.if_branch : node.else_branch
          return if surviving_branch.nil? && (node.elsif? || node.else?)

          new_node = if node.elsif? && result
                       "else\n  #{range_with_comments(node.if_branch).source}"
                     elsif node.elsif? && !result
                       "else\n  #{node.else_branch.source}"
                     elsif node.if_branch && result
                       node.if_branch.source
                     elsif node.elsif_conditional?
                       "#{node.else_branch.source.sub('elsif', 'if')}\nend"
                     elsif node.else? || node.ternary?
                       node.else_branch.source
                     elsif removable?(node)
                       '' # Equivalent to removing the node
                     else
                       'nil'
                     end

          add_offense(cond) do |corrector|
            next if surviving_branch&.begin_type? && modifier_if?(node.parent)

            replace_node(corrector, node, new_node)
          end
        end

        def modifier_if?(node)
          return false if node.nil?

          node.if_type? && node.modifier_form?
        end

        def removable?(node)
          return false if node.value_used?
          return true unless (parent = node.parent)
          return true if parent.type?(:begin, :kwbegin, :when)

          parent.type?(:if, :while, :until) && parent.loc?(:end)
        end

        def replace_node(corrector, node, replacement)
          return if node.each_ancestor.any? { |ancestor| ignored_node?(ancestor) }

          corrector.replace(node, replacement)
          ignore_node(node)
        end
      end
    end
  end
end
