# frozen_string_literal: true

module RuboCop
  module Cop
    module Style
      # Checks for parentheses around the arguments in method
      # definitions. Both instance and class/singleton methods are checked.
      #
      # Regardless of style, parentheses are necessary for:
      #
      # 1. Endless methods
      # 2. Argument lists containing a `forward-arg` (`...`)
      # 3. Argument lists containing an anonymous rest arguments forwarding (`*`)
      # 4. Argument lists containing an anonymous keyword rest arguments forwarding (`**`)
      # 5. Argument lists containing an anonymous block forwarding (`&`)
      #
      # Removing the parens would be a syntax error here.
      #
      # @example EnforcedStyle: require_parentheses (default)
      #   # The `require_parentheses` style requires method definitions
      #   # to always use parentheses
      #
      #   # bad
      #   def bar num1, num2
      #     num1 + num2
      #   end
      #
      #   def foo descriptive_var_name,
      #           another_descriptive_var_name,
      #           last_descriptive_var_name
      #     do_something
      #   end
      #
      #   # good
      #   def bar(num1, num2)
      #     num1 + num2
      #   end
      #
      #   def foo(descriptive_var_name,
      #           another_descriptive_var_name,
      #           last_descriptive_var_name)
      #     do_something
      #   end
      #
      # @example EnforcedStyle: require_no_parentheses
      #   # The `require_no_parentheses` style requires method definitions
      #   # to never use parentheses
      #
      #   # bad
      #   def bar(num1, num2)
      #     num1 + num2
      #   end
      #
      #   def foo(descriptive_var_name,
      #           another_descriptive_var_name,
      #           last_descriptive_var_name)
      #     do_something
      #   end
      #
      #   # good
      #   def bar num1, num2
      #     num1 + num2
      #   end
      #
      #   def foo descriptive_var_name,
      #           another_descriptive_var_name,
      #           last_descriptive_var_name
      #     do_something
      #   end
      #
      # @example EnforcedStyle: require_no_parentheses_except_multiline
      #   # The `require_no_parentheses_except_multiline` style prefers no
      #   # parentheses when method definition arguments fit on single line,
      #   # but prefers parentheses when arguments span multiple lines.
      #
      #   # bad
      #   def bar(num1, num2)
      #     num1 + num2
      #   end
      #
      #   def foo descriptive_var_name,
      #           another_descriptive_var_name,
      #           last_descriptive_var_name
      #     do_something
      #   end
      #
      #   # good
      #   def bar num1, num2
      #     num1 + num2
      #   end
      #
      #   def foo(descriptive_var_name,
      #           another_descriptive_var_name,
      #           last_descriptive_var_name)
      #     do_something
      #   end
      class MethodDefParentheses < Base
        include ConfigurableEnforcedStyle
        include RangeHelp
        extend AutoCorrector

        MSG_PRESENT = 'Use def without parentheses.'
        MSG_MISSING = 'Use def with parentheses when there are parameters.'

        def on_def(node)
          args = node.arguments

          if require_parentheses?(args)
            if arguments_without_parentheses?(node)
              missing_parentheses(node)
            else
              correct_style_detected
            end
          elsif forced_parentheses?(node)
            correct_style_detected
          elsif parentheses?(args)
            unwanted_parentheses(args)
          end
        end
        alias on_defs on_def

        private

        def correct_arguments(arg_node, corrector)
          corrector.replace(arg_node.loc.begin, ' ')

          if code_after_arguments?(arg_node)
            corrector.replace(arg_node.loc.end, ';')
          else
            corrector.remove(arg_node.loc.end)
          end
        end

        def code_after_arguments?(arg_node)
          closing = arg_node.loc.end
          rest = closing.source_line[(closing.column + 1)..].strip

          !rest.empty? && !rest.start_with?(';', '#')
        end

        def forced_parentheses?(node)
          # Regardless of style, parentheses are necessary for:
          # 1. Endless methods
          # 2. Argument lists containing a `forward-arg` (`...`)
          # 3. Argument lists containing an anonymous rest arguments forwarding (`*`)
          # 4. Argument lists containing an anonymous keyword rest arguments forwarding (`**`)
          # 5. Argument lists containing an anonymous block forwarding (`&`)
          # 6. Argument lists that begin on a line below the method name
          # 7. Argument lists that begin with a destructuring parameter (`(a, b)`)
          # 8. Argument lists with a trailing comma
          # Removing the parens would be a syntax error, or a change of the parameters, here.
          node.endless? || anonymous_arguments?(node) || arguments_on_own_line?(node) ||
            destructuring_first_argument?(node) || trailing_comma?(node)
        end

        def require_parentheses?(args)
          style == :require_parentheses ||
            (style == :require_no_parentheses_except_multiline && args.multiline?)
        end

        def arguments_without_parentheses?(node)
          node.arguments? && !parentheses?(node.arguments)
        end

        def missing_parentheses(node)
          location = node.arguments.source_range

          add_offense(location, message: MSG_MISSING) do |corrector|
            corrector.replace(range_before_arguments(node), '(')
            corrector.insert_after(location, ')')

            unexpected_style_detected 'require_no_parentheses'
          end
        end

        def range_before_arguments(node)
          range = node.loc.name.end.join(node.arguments.source_range.begin)
          last_line_break = range.source.rindex("\n")

          last_line_break ? range.resize(last_line_break) : range
        end

        def unwanted_parentheses(args)
          add_offense(args, message: MSG_PRESENT) do |corrector|
            # offense is registered on args node when parentheses are unwanted
            correct_arguments(args, corrector)
            unexpected_style_detected 'require_parentheses'
          end
        end

        def anonymous_arguments?(node)
          return true if node.arguments.any? do |arg|
            arg.forward_arg_type? || (arg.type?(:restarg, :kwrestarg) && arg.name.nil?)
          end
          return false unless (last_argument = node.last_argument)

          last_argument.blockarg_type? && last_argument.name.nil?
        end

        def arguments_on_own_line?(node)
          return false unless (first_argument = node.first_argument)
          return false unless parentheses?(node.arguments)

          node.arguments.loc.begin.line != first_argument.first_line
        end

        def destructuring_first_argument?(node)
          node.first_argument&.mlhs_type?
        end

        def trailing_comma?(node)
          return false unless parentheses?(node.arguments)

          token = processed_source.tokens_within(node.arguments)[0...-1].reverse_each.find do |t|
            !t.comment?
          end
          token&.comma?
        end
      end
    end
  end
end
