# frozen_string_literal: true

module RuboCop
  module Cop
    module Style
      # Checks for `if` and `unless` statements that would fit on one line if
      # written as modifier `if`/`unless`. The cop also checks for modifier
      # `if`/`unless` lines that exceed the maximum line length.
      #
      # The maximum line length is configured in the `Layout/LineLength`
      # cop. The tab size is configured in the `IndentationWidth` of the
      # `Layout/IndentationStyle` cop.
      #
      # One-line pattern matching is always allowed. To ensure that there are few cases
      # where the match variable is not used, and to prevent oversights. The variable `x`
      # becomes undefined and raises `NameError` when the following example is changed to
      # the modifier form:
      #
      # [source,ruby]
      # ----
      # if [42] in [x]
      #   x # `x` is undefined when using modifier form.
      # end
      # ----
      #
      # The code `def method_name = body if condition` is considered a bad case by
      # `Style/AmbiguousEndlessMethodDefinition` cop. So, to respect the user's intention to use
      # an endless method definition in the `if` body, the following code is allowed:
      #
      # [source,ruby]
      # ----
      # if condition
      #   def method_name = body
      # end
      # ----
      #
      # NOTE: It is allowed when `defined?` argument has an undefined value,
      # because using the modifier form causes the following incompatibility:
      #
      # [source,ruby]
      # ----
      # unless defined?(undefined_foo)
      #   undefined_foo = 'default_value'
      # end
      # undefined_foo # => 'default_value'
      #
      # undefined_bar = 'default_value' unless defined?(undefined_bar)
      # undefined_bar # => nil
      # ----
      #
      # @example
      #   # bad
      #   if condition
      #     do_stuff(bar)
      #   end
      #
      #   unless qux.empty?
      #     Foo.do_something
      #   end
      #
      #   do_something_with_a_long_name(arg) if long_condition_that_prevents_code_fit_on_single_line
      #
      #   # good
      #   do_stuff(bar) if condition
      #   Foo.do_something unless qux.empty?
      #
      #   if long_condition_that_prevents_code_fit_on_single_line
      #     do_something_with_a_long_name(arg)
      #   end
      #
      #   if short_condition # a long comment that makes it too long if it were just a single line
      #     do_something
      #   end
      #
      class IfUnlessModifier < Base
        include StatementModifier
        include RangeHelp
        include CommentsHelp
        extend AutoCorrector

        MSG_USE_MODIFIER = 'Favor modifier `%<keyword>s` usage when having a ' \
                           'single-line body. Another good alternative is ' \
                           'the usage of control flow `&&`/`||`.'
        MSG_USE_MODIFIER_PARENS = 'Favor modifier `%<keyword>s` usage when having a ' \
                                  'single-line body. Wrap the expression in parentheses ' \
                                  'to keep the current behavior, as it is part of a ' \
                                  'larger expression.'
        MSG_USE_NORMAL = 'Modifier form of `%<keyword>s` makes the line too long.'

        def self.autocorrect_incompatible_with
          [Style::MethodCallWithArgsParentheses, Style::Next, Style::SoleNestedConditional]
        end

        def self.autocorrect_before
          [Layout::LineLength]
        end

        # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity
        def on_if(node)
          return if endless_method?(node.body) || node.each_ancestor(:dstr).any?

          condition = node.condition
          return if defined_nodes(condition).any? { |n| defined_argument_is_undefined?(node, n) } ||
                    pattern_matching_nodes(condition).any?

          return unless (msg = message(node))
          return if modifier_sharing_line_in_logical_operator?(node)

          add_offense(node.loc.keyword, message: format(msg, keyword: node.keyword)) do |corrector|
            next if part_of_ignored_node?(node)
            next if another_modifier_if_on_same_line?(node)

            autocorrect(corrector, node)
            ignore_node(node)
          end
        end

        private

        def endless_method?(body)
          body&.any_def_type? && body.endless?
        end

        def defined_nodes(condition)
          if condition.defined_type?
            [condition]
          else
            condition.each_descendant(:defined?)
          end
        end

        def defined_argument_is_undefined?(if_node, defined_node)
          defined_argument = defined_node.first_argument
          return false unless defined_argument.type?(:lvar, :send)

          if_node.left_siblings.none? do |sibling|
            sibling.respond_to?(:lvasgn_type?) && sibling.lvasgn_type? &&
              sibling.name == defined_argument.node_parts[0]
          end
        end

        def pattern_matching_nodes(condition)
          if condition.any_match_pattern_type?
            [condition]
          else
            condition.each_descendant(:any_match_pattern)
          end
        end

        def message(node)
          if single_line_as_modifier?(node) && !named_capture_in_condition?(node)
            parenthesize?(node) ? MSG_USE_MODIFIER_PARENS : MSG_USE_MODIFIER
          elsif too_long_due_to_modifier?(node)
            MSG_USE_NORMAL
          end
        end

        def autocorrect(corrector, node)
          replacement = if node.modifier_form?
                          replacement_for_modifier_form(corrector, node)
                        else
                          to_modifier_form(node)
                        end
          corrector.replace(node, replacement)
        end

        def replacement_for_modifier_form(corrector, node)
          comment = comment_on_node_line(node)
          if comment && too_long_due_to_comment_after_modifier?(node, comment)
            remove_comment(corrector, node, comment)

            return to_modifier_form_with_move_comment(node, indent(node), comment)
          end

          heredoc_ranges = heredoc_ranges_in(node)
          unless heredoc_ranges.empty?
            remove_heredoc(corrector, heredoc_ranges)

            return to_normal_form_with_heredoc(node, indent(node))
          end

          to_normal_form(node, indent(node))
        end

        def too_long_due_to_modifier?(node)
          node.modifier_form? && too_long_single_line?(node) &&
            !another_statement_on_same_line?(node)
        end

        def too_long_due_to_comment_after_modifier?(node, comment)
          source_length = processed_source.lines[node.first_line - 1].length

          max_line_length.between?(source_length - comment.source_range.length, source_length)
        end

        def too_long_single_line?(node)
          range = node.source_range
          range.single_line? && !acceptable_line_length?(range.source_line, range.first_line)
        end

        def named_capture_in_condition?(node)
          node.condition.match_with_lvasgn_type?
        end

        def non_eligible_node?(node)
          non_simple_if_unless?(node) || node.chained? || node.nested_conditional? ||
            multiline_inside_collection?(node) || super
        end

        def multiline_inside_collection?(node)
          return false if node.modifier_form?
          return false unless (collection = find_containing_collection(node))

          collection.children.any? { |child| sibling_if_shares_line?(child, node) }
        end

        def sibling_if_shares_line?(child, node)
          inner = unwrap_begin(child)
          inner&.if_type? && !inner.ternary? && shares_line_with?(inner, node)
        end

        def unwrap_begin(node)
          return unless node.is_a?(RuboCop::AST::Node)

          node = node.value if node.pair_type?
          node.begin_type? ? node.children.first : node
        end

        def shares_line_with?(inner, node)
          same_line?(inner, node.loc.end) || same_line?(inner.loc.end, node)
        end

        def find_containing_collection(node)
          parent = node.parent
          return collection_from_ancestor(parent) unless parent&.begin_type?

          collection_from_ancestor(parent.parent)
        end

        def collection_from_ancestor(node)
          return node if node&.type?(:array, :call, :and, :or)

          node.parent if node&.type?(:pair)
        end

        def modifier_sharing_line_in_logical_operator?(node)
          collection = find_containing_collection(node)
          return false if !node.modifier_form? || !collection&.operator_keyword?

          another_modifier_if_on_same_line?(node)
        end

        def another_modifier_if_on_same_line?(node)
          collection = find_containing_collection(node)
          return false unless collection

          line = node.source_range.line
          collection.each_descendant(:if).any? do |sibling|
            sibling != node && sibling.modifier_form? && sibling.source_range.line == line
          end
        end

        def non_simple_if_unless?(node)
          node.ternary? || node.elsif? || node.else?
        end

        def another_statement_on_same_line?(node)
          line_no = node.source_range.last_line

          # traverse the AST upwards until we find a 'begin' node
          # we want to look at the following child and see if it is on the
          #   same line as this 'if' node
          while node && !node.begin_type?
            index = node.sibling_index
            node  = node.parent
          end

          node && (sibling = node.children[index + 1]) && sibling.source_range.first_line == line_no
        end

        def to_normal_form(node, indentation)
          <<~RUBY.chomp
            #{node.keyword} #{node.condition.source}
            #{indentation}  #{node.body.source}
            #{indentation}end
          RUBY
        end

        def remove_heredoc(corrector, heredoc_ranges)
          heredoc_ranges.each do |range|
            corrector.remove(range_by_whole_lines(range, include_final_newline: true))
          end
        end

        def to_normal_form_with_heredoc(node, indentation)
          [
            "#{node.keyword} #{node.condition.source}",
            *heredoc_ranges_in(node.condition).map(&:source),
            "#{indentation}  #{node.body.source}",
            *heredoc_ranges_in(node.if_branch).map(&:source),
            "#{indentation}end"
          ].join("\n")
        end

        def to_modifier_form_with_move_comment(node, indentation, comment)
          <<~RUBY.chomp
            #{comment.source}
            #{indentation}#{node.body.source} #{node.keyword} #{node.condition.source}
          RUBY
        end

        def heredoc_ranges_in(body)
          ranges = body.each_node(:any_str).select(&:heredoc?).map do |heredoc|
            range_by_whole_lines(heredoc.loc.heredoc_body.join(heredoc.loc.heredoc_end))
          end
          # A heredoc opened in another heredoc's interpolation is moved along with it.
          ranges.reject { |range| ranges.any? { |other| other.contains?(range) } }
        end

        def comment_on_node_line(node)
          processed_source.comment_at_line(node.first_line)
        end

        def remove_comment(corrector, _node, comment)
          corrector.remove(range_with_surrounding_space(range: comment.source_range, side: :left))
        end
      end
    end
  end
end
