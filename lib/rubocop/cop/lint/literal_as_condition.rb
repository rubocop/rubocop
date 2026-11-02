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
        STATEMENT_PARENT_TYPES = %i[
          begin kwbegin block numblock itblock class module sclass ensure
        ].freeze
        PRIMARY_TYPES = %i[
          lvar ivar cvar gvar nth_ref back_ref const self zsuper kwbegin case case_match for
        ].freeze
        BODY_TYPES = %i[when in_pattern resbody def defs any_block].freeze
        INTERPOLATING_TYPES = %i[dstr dsym xstr regexp].freeze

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
                       branch_source(node, node.if_branch)
                     elsif node.elsif_conditional?
                       "#{node.else_branch.source.sub('elsif', 'if')}\nend"
                     elsif node.else? || node.ternary?
                       branch_source(node, node.else_branch)
                     elsif removable?(node)
                       '' # Equivalent to removing the node
                     else
                       'nil'
                     end

          add_offense(cond) do |corrector|
            next if void_value_expression?(surviving_branch) && value_required?(node)

            replace_node(corrector, node, new_node)
          end
        end

        def branch_source(node, branch)
          return branch.source if statement?(node) || primary?(branch)

          "(#{branch.source})"
        end

        def statement?(node)
          parent = node.parent
          return true if parent.nil? || parent.type?(*STATEMENT_PARENT_TYPES)
          return !parent.endless? if parent.any_def_type?
          return false if modifier_or_ternary?(parent)

          statement_branch?(node, parent)
        end

        def modifier_or_ternary?(node)
          return false unless node.type?(:if, :while, :until)

          node.modifier_form? || (node.if_type? && node.ternary?)
        end

        def statement_branch?(node, parent)
          case parent.type
          when :if
            !node.equal?(parent.condition)
          when :when, :in_pattern, :resbody, :for, :while, :until
            node.equal?(parent.body)
          when :case, :case_match
            node.equal?(parent.else_branch)
          else
            false
          end
        end

        def primary?(node)
          return true if node.type?(*PRIMARY_TYPES)
          return primary_literal?(node) if node.literal?
          return !node.loc.begin.nil? if node.begin_type?
          return primary_call?(node) if node.type?(:call, :super, :yield)

          primary_compound?(node)
        end

        def primary_literal?(node)
          return !node.source.start_with?('-') if node.numeric_type?

          !node.range_type?
        end

        def primary_compound?(node)
          case node.type
          when :if
            !node.modifier_form? && !node.ternary?
          when :while, :until
            !node.modifier_form?
          when :block, :numblock, :itblock
            node.braces? && primary_call?(node.send_node)
          else
            false
          end
        end

        def primary_call?(node)
          return node.method?(:[]) if node.operator_method?

          node.arguments.empty? || node.parenthesized?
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

        def value_required?(node)
          parent = node.parent
          return false if parent.nil?
          return statement_value_required?(node, parent) if parent.type?(:begin, :kwbegin, :ensure)
          return value_required?(parent) if turns_void?(parent, node)
          return false if parent.rescue_type?
          return body_value_required?(node, parent) if parent.type?(*BODY_TYPES)

          operand = value_operand(parent)
          operand.nil? || node.equal?(operand)
        end

        def statement_value_required?(node, parent)
          return false if parent.type?(:begin, :kwbegin) && !node.equal?(parent.children.last)
          return false if parent.begin_type? && parent.parent&.type?(*INTERPOLATING_TYPES)

          value_required?(parent)
        end

        def turns_void?(parent, void_node)
          case parent.type
          when :if
            if_turns_void?(parent, void_node)
          when :rescue
            rescue_turns_void?(parent, void_node)
          else
            false
          end
        end

        def if_turns_void?(if_node, void_node)
          return false if void_node.equal?(if_node.condition)

          void_part?(if_node.if_branch, void_node) && void_part?(if_node.else_branch, void_node)
        end

        def rescue_turns_void?(rescue_node, void_node)
          return false unless void_part?(rescue_node.body, void_node)
          return true if void_body_enough?(rescue_node)
          return void_part?(rescue_node.else_branch, void_node) if rescue_node.else?

          rescue_node.resbody_branches.all? { |resbody| void_part?(resbody.body, void_node) }
        end

        def void_body_enough?(rescue_node)
          parent = rescue_node.parent
          return false unless parent

          parent.ensure_type? || parent.assignment?
        end

        def void_part?(part, void_node)
          part.equal?(void_node) || void_branch?(part)
        end

        def void_branch?(node)
          node = node.children.last while node&.begin_type?
          return false unless node
          return void_branch?(node.if_branch) && void_branch?(node.else_branch) if node.if_type?

          node.type?(:return, :break, :next)
        end

        def body_value_required?(node, parent)
          return true unless node.equal?(parent.body)
          return false unless parent.resbody_type?

          rescue_node = parent.parent
          rescue_turns_void?(rescue_node, node) && value_required?(rescue_node)
        end

        def value_operand(node)
          case node.type
          when :if, :case, :case_match, :while, :until, :while_post, :until_post
            node.condition
          when :and, :or
            node.lhs
          when :for
            node.collection
          end
        end
      end
    end
  end
end
