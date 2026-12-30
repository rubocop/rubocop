# frozen_string_literal: true

module RuboCop
  module Cop
    module Style
      class MethodCallWithArgsParentheses
        # Style require_parentheses
        module RequireParentheses
          include Parentheses

          REQUIRE_MSG = 'Use parentheses for method calls with arguments.'
          private_constant :REQUIRE_MSG

          private

          def require_parentheses(node)
            return if allowed_method_name?(node.method_name)
            return if matches_allowed_pattern?(node.method_name)
            return if eligible_for_parentheses_omission?(node)
            return unless node.arguments? && !node.parenthesized?

            add_offense(node, message: REQUIRE_MSG) do |corrector|
              corrector.replace(opening_parenthesis_range(node), '(')

              corrector.insert_after(args_end(node), ')') unless args_parenthesized?(node)
            end
          end

          def opening_parenthesis_range(node)
            gap = args_begin(node)
            first_argument = node.first_argument

            if args_parenthesized?(node)
              gap.begin.join(first_argument.loc.begin)
            elsif gap.begin_pos == first_argument.source_range.begin_pos
              gap.begin
            else
              gap
            end
          end

          def allowed_method_name?(name)
            allowed_method?(name) || matches_allowed_pattern?(name)
          end

          def eligible_for_parentheses_omission?(node)
            return true if do_end_block_in_command_arguments?(node)

            node.operator_method? || node.setter_method? || ignored_macro?(node)
          end

          def included_macros_list
            @included_macros_list ||= cop_config.fetch('IncludedMacros', []).map(&:to_sym).freeze
          end

          def included_macro_patterns
            @included_macro_patterns ||=
              cop_config.fetch('IncludedMacroPatterns', [])
                        .map { |pattern| Regexp.new(pattern) }.freeze
          end

          def matches_included_macro_pattern?(method_name)
            included_macro_patterns.any? do |pattern|
              pattern.match?(method_name.to_s)
            end
          end

          def ignored_macro?(node)
            cop_config['IgnoreMacros'] &&
              node.macro? &&
              !included_macros_list.include?(node.method_name) &&
              !matches_included_macro_pattern?(node.method_name)
          end
        end
      end
    end
  end
end
