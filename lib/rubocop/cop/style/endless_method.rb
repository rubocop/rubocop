# frozen_string_literal: true

module RuboCop
  module Cop
    module Style
      # Checks for endless methods.
      #
      # It can enforce endless method definitions whenever possible or with single line methods.
      # It can also disallow multiline endless method definitions or all endless definitions.
      #
      # `require_single_line` style enforces endless method definitions for single line methods.
      # `require_always` style enforces endless method definitions for single statement methods.
      #
      # Other method definition types are not considered by this cop.
      #
      # The supported styles are:
      #
      # * allow_single_line (default) - only single line endless method definitions are allowed.
      # * allow_always - all endless method definitions are allowed.
      # * disallow - all endless method definitions are disallowed.
      # * require_single_line - endless method definitions are required for single line methods.
      # * require_always - all endless method definitions are required.
      #
      # NOTE: Incorrect endless method definitions will always be
      # corrected to a multi-line definition.
      #
      # @example EnforcedStyle: allow_single_line (default)
      #   # bad, multi-line endless method
      #   def my_method = x.foo
      #                    .bar
      #                    .baz
      #
      #   # good
      #   def my_method
      #     x
      #   end
      #
      #   # good
      #   def my_method = x
      #
      #   # good
      #   def my_method
      #     x.foo
      #      .bar
      #      .baz
      #   end
      #
      # @example EnforcedStyle: allow_always
      #   # good
      #   def my_method
      #     x
      #   end
      #
      #   # good
      #   def my_method = x
      #
      #   # good
      #   def my_method = x.foo
      #                    .bar
      #                    .baz
      #
      #   # good
      #   def my_method
      #     x.foo
      #      .bar
      #      .baz
      #   end
      #
      # @example EnforcedStyle: disallow
      #   # bad
      #   def my_method = x
      #
      #   # bad
      #   def my_method = x.foo
      #                    .bar
      #                    .baz
      #
      #   # good
      #   def my_method
      #     x
      #   end
      #
      #   # good
      #   def my_method
      #     x.foo
      #      .bar
      #      .baz
      #   end
      #
      # @example EnforcedStyle: require_single_line
      #   # bad
      #   def my_method
      #     x
      #   end
      #
      #   # bad
      #   def my_method = x.foo
      #                    .bar
      #                    .baz
      #
      #   # good
      #   def my_method = x
      #
      #   # good
      #   def my_method
      #     x.foo
      #      .bar
      #      .baz
      #   end
      #
      # @example EnforcedStyle: require_always
      #   # bad
      #   def my_method
      #     x
      #   end
      #
      #   # bad
      #   def my_method
      #     x.foo
      #      .bar
      #      .baz
      #   end
      #
      #   # good
      #   def my_method = x
      #
      #   # good
      #   def my_method = x.foo
      #                    .bar
      #                    .baz
      #
      class EndlessMethod < Base
        include ConfigurableEnforcedStyle
        include LineLengthHelp
        include EndlessMethodRewriter
        include EndlessMethodBodyHelp
        extend TargetRubyVersion
        extend AutoCorrector

        minimum_target_ruby_version 3.0

        STRING_BEGIN_TYPES = %i[tSTRING_BEG tXSTRING_BEG].freeze
        CORRECTION_STYLES = %w[multiline single_line].freeze
        MSG = 'Avoid endless method definitions.'
        MSG_MULTI_LINE = 'Avoid endless method definitions with multiple lines.'
        MSG_REQUIRE_SINGLE = 'Use endless method definitions for single line methods.'
        MSG_REQUIRE_ALWAYS = 'Use endless method definitions.'

        # `Style/MethodDefParentheses` adds the same parentheses a parameter list needs in
        # an endless definition, so letting both correct in the same pass would double them.
        # `Style/GuardClause` and `Style/IdenticalConditionalBranches` turn a body that is
        # a single conditional into several statements, which an endless definition cannot hold.
        # `Style/RaiseArgs` would drop the parentheses of a `raise` that becomes
        # the body in the same pass, which a method passed as an argument needs.
        # `Style/IfUnlessModifier` and `Style/WhileUntilModifier` would turn the body into
        # a modifier form, which then applies to the whole endless definition.
        # `Lint/LiteralAsCondition` and `Lint/UselessTimes` replace the body with
        # the statements inside it, which an endless definition may not hold.
        def self.autocorrect_incompatible_with
          [
            Lint::LiteralAsCondition,
            Lint::UselessAssignment,
            Lint::UselessTimes,
            Style::GuardClause,
            Style::IdenticalConditionalBranches,
            Style::IfUnlessModifier,
            Style::MethodCallWithArgsParentheses,
            Style::MethodDefParentheses,
            Style::RaiseArgs,
            Style::RedundantSelfAssignmentBranch,
            Style::WhileUntilModifier
          ]
        end

        def on_def(node)
          return if node.assignment_method? || use_heredoc?(node)

          case style
          when :allow_single_line, :allow_always
            handle_allow_style(node)
          when :disallow
            handle_disallow_style(node)
          when :require_single_line
            handle_require_single_line_style(node)
          when :require_always
            handle_require_always_style(node)
          end
        end
        alias on_defs on_def

        private

        def handle_allow_style(node)
          return unless node.endless?
          return if node.single_line? || style == :allow_always

          add_offense(node, message: MSG_MULTI_LINE) do |corrector|
            next if nested_in_multiline_correction?(node)

            correct_to_multiline(corrector, node)
          end
        end

        def handle_require_single_line_style(node)
          if node.endless? && node.multiline?
            add_offense(node, message: MSG_MULTI_LINE) do |corrector|
              next if nested_in_multiline_correction?(node)

              correct_to_multiline(corrector, node)
            end
          elsif convertible_to_endless?(node) && single_line_when_made_endless?(node)
            add_offense(node, message: MSG_REQUIRE_SINGLE) do |corrector|
              next if nested_in_multiline_correction?(node)

              correct_to_endless(corrector, node)
            end
          end
        end

        def handle_require_always_style(node)
          return unless convertible_to_endless?(node)

          add_offense(node, message: MSG_REQUIRE_ALWAYS) do |corrector|
            correct_to_endless(corrector, node)
          end
        end

        def convertible_to_endless?(node)
          !node.endless? && can_be_made_endless?(node) &&
            !too_long_when_made_endless?(node) && !ambiguous_when_made_endless?(node)
        end

        def handle_disallow_style(node)
          return unless node.endless?

          add_offense(node) do |corrector|
            next if nested_in_multiline_correction?(node)

            correct_to_multiline(corrector, node)
          end
        end

        def nested_in_multiline_correction?(node)
          node.each_ancestor(:any_def).any? do |ancestor|
            corrected_to_multiline?(ancestor)
          end
        end

        def corrected_to_multiline?(node)
          return false if !node.endless? || use_heredoc?(node)

          case style
          when :disallow
            true
          when :allow_single_line, :require_single_line
            node.multiline?
          else
            false
          end
        end

        def use_heredoc?(node)
          return false unless (body = node.body)
          return true if body.each_node(:any_str).any?(&:heredoc?)
          return false if !node.endless? && node.single_line?

          heredoc_before_signature_end?(signature_end(node))
        end

        def signature_end(node)
          node.arguments.any? ? node.arguments.source_range.end : node.loc.name.end
        end

        def heredoc_before_signature_end?(signature_end)
          return false unless signature_end.source_line.include?('<<')

          range = signature_end.adjust(begin_pos: -signature_end.column)
          processed_source.tokens_within(range).any? do |token|
            STRING_BEGIN_TYPES.include?(token.type) && token.text.start_with?('<<')
          end
        end

        def correct_to_endless(corrector, node)
          if unparenthesized_arguments?(node)
            corrector.replace(name_to_arguments_range(node), '(')
            corrector.replace(signature_to_body_range(node), ') = ')
          else
            corrector.replace(signature_to_body_range(node), ' = ')
          end

          corrector.remove(body_to_end_range(node))
        end

        def unparenthesized_arguments?(node)
          node.arguments.any? && !node.arguments.loc.begin
        end

        def name_to_arguments_range(node)
          node.loc.name.end.join(node.arguments.source_range.begin)
        end

        def signature_to_body_range(node)
          signature_end(node).join(node.body.source_range.begin)
        end

        def body_to_end_range(node)
          node.body.source_range.end.join(node.loc.end.end)
        end

        def endless_replacement(node)
          <<~RUBY.strip
            def #{receiver(node)}#{node.method_name}#{arguments(node)} = #{node.body.source}
          RUBY
        end

        def arguments(node, missing = '')
          return missing unless node.arguments.any?
          return parenthesized_arguments(node) if unparenthesized_arguments?(node)

          node.arguments.source
        end

        def parenthesized_arguments(node)
          padding = space_inside_parens? ? ' ' : ''

          "(#{padding}#{node.arguments.source}#{padding})"
        end

        def space_inside_parens?
          return false unless config.cop_enabled?('Layout/SpaceInsideParens')

          config.for_cop('Layout/SpaceInsideParens')['EnforcedStyle'] != 'no_space'
        end

        def can_be_made_endless?(node)
          return false unless node.body
          return false if comment_in_discarded_range?(node)

          endless_method_body?(node.body)
        end

        def single_line_when_made_endless?(node)
          !endless_replacement(node).include?("\n")
        end

        def ambiguous_when_made_endless?(node)
          (operation = ambiguous_operation(node)) && ambiguous_enclosing_operation?(operation)
        end

        # @!method ambiguous_operation(node)
        def_node_matcher :ambiguous_operation, <<~PATTERN
          ^${
            (if _ <any_def _>)
            ({and or} any_def _)
            ({while until} _ any_def)
          }
        PATTERN

        def ambiguous_enclosing_operation?(operation)
          operation.operator_keyword? || operation.modifier_form?
        end

        def too_long_when_made_endless?(node)
          return false unless config.cop_enabled?('Layout/LineLength')

          line_length(line_when_made_endless(node)) > max_line_length
        end

        def comment_in_discarded_range?(node)
          discarded_ranges = [signature_to_body_range(node), body_to_end_range(node)]

          processed_source.each_comment_in_lines(node.first_line..node.last_line).any? do |comment|
            discarded_ranges.any? { |range| range.contains?(comment.source_range) }
          end
        end

        def line_when_made_endless(node)
          keyword_element = node.loc.keyword
          code_before = keyword_element.source_line[0...keyword_element.column]
          end_element = node.loc.end
          code_after = end_element.source_line[end_element.last_column..]

          "#{code_before}#{endless_replacement(node)}#{code_after}"
        end
      end
    end
  end
end
