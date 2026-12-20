# frozen_string_literal: true

module RuboCop
  module Cop
    # This class autocorrects lambda literal to method notation.
    class LambdaLiteralToMethodCorrector
      def initialize(block_node)
        @block_node = block_node
        @method     = block_node.send_node
        @arguments  = block_node.arguments
      end

      def call(corrector)
        # Check for unparenthesized args' preceding and trailing whitespaces.
        remove_unparenthesized_whitespace(corrector)

        if block_node.block_type?
          # Avoid correcting to `lambdado` by inserting whitespace
          # if none exists before or after the lambda arguments.
          insert_separating_space(corrector)

          remove_arguments(corrector)
        end

        replace_selector(corrector)

        replace_delimiters(corrector)

        insert_arguments(corrector)
      end

      def replace_delimiters?
        !block_node.braces? && arg_to_unparenthesized_call?
      end

      private

      attr_reader :block_node, :method, :arguments

      def remove_unparenthesized_whitespace(corrector)
        return if arguments.empty? || arguments.parenthesized_call?

        remove_leading_whitespace(corrector)
        remove_trailing_whitespace(corrector)
      end

      def insert_separating_space(corrector)
        return unless needs_separating_space?

        corrector.insert_before(block_begin, ' ')
      end

      def replace_selector(corrector)
        corrector.replace(method, 'lambda')
      end

      def remove_arguments(corrector)
        return if arguments.empty_and_without_delimiters?

        corrector.remove(arguments)
      end

      def insert_arguments(corrector)
        return if arguments.empty?

        arg_str = " |#{lambda_arg_string}|"
        corrector.insert_after(block_node.loc.begin, arg_str)
      end

      def remove_leading_whitespace(corrector)
        corrector.remove_preceding(
          arguments,
          arguments.source_range.begin_pos -
            block_node.send_node.source_range.end_pos
        )
      end

      def remove_trailing_whitespace(corrector)
        whitespace = arguments.source_range.end.join(block_begin.begin)
        corrector.replace(whitespace, ' ') if whitespace.size > 1
      end

      def replace_delimiters(corrector)
        return unless replace_delimiters?

        corrector.insert_after(block_begin, ' ') unless separating_space?

        corrector.replace(block_begin, '{')
        corrector.replace(block_end, '}')
      end

      def lambda_arg_string
        # Block-local (shadow) arguments are separated from regular arguments by a
        # `;`; joining everything with `,` would turn them into extra parameters
        # and change the lambda's arity.
        regular, shadow = arguments.children.partition { |arg| !arg.shadowarg_type? }
        arg_string = regular.map { |arg| argument_source(arg) }.join(', ')
        arg_string += "; #{shadow.map(&:source).join(', ')}" unless shadow.empty?
        arg_string
      end

      def needs_separating_space?
        (block_begin.begin_pos == arguments_end_pos &&
          selector_end.end_pos == arguments_begin_pos) ||
          block_begin.begin_pos == selector_end.end_pos
      end

      def arguments_end_pos
        arguments.loc.end&.end_pos
      end

      def arguments_begin_pos
        arguments.loc.begin&.begin_pos
      end

      def block_end
        block_node.loc.end
      end

      def block_begin
        block_node.loc.begin
      end

      def selector_end
        method.loc.selector.end
      end

      # A `do` block binds to the leftmost call written without parentheses, so
      # the lambda can be anywhere inside an argument of such a call and not only
      # be the argument itself, e.g. `foo a || -> do end`.
      def arg_to_unparenthesized_call?
        current_node = block_node

        while (parent = current_node.parent)
          return true if unparenthesized_argument?(current_node, parent)
          break if delimits?(parent, current_node)

          current_node = parent
        end

        false
      end

      def unparenthesized_argument?(node, parent)
        return false unless parent.type?(:call, :super, :yield)
        return false if parent.parenthesized? || !argument_of?(node, parent)

        !parent.call_type? || !(parent.operator_method? || parent.assignment_method?)
      end

      # Whether a `do` block inside `parent` can't bind to anything outside it.
      def delimits?(parent, node)
        return true if parent.type?(:begin, :kwbegin)
        return !node.equal?(parent.send_node) if parent.any_block_type?
        return parent.square_brackets? if parent.array_type?
        return parent.braces? if parent.hash_type?

        parent.type?(:call, :super, :yield) && parent.parenthesized? && argument_of?(node, parent)
      end

      def argument_of?(node, parent)
        parent.arguments.any? { |argument| argument.equal?(node) }
      end

      def separating_space?
        block_begin.source_buffer.source[block_begin.begin_pos + 2].match?(/\s/)
      end

      def argument_source(argument)
        return argument.source unless argument.type?(:optarg, :kwoptarg)
        return argument.source unless operator_expression?(argument.default_value)

        default_value = argument.default_value
        name = argument.source_range.begin.join(default_value.source_range.begin).source

        "#{name}(#{default_value.source})"
      end

      def operator_expression?(node)
        return true if node.type?(:range, :if, :and, :or)
        return false unless node.call_type?

        node.operator_method? && !node.method?(:[])
      end
    end
  end
end
