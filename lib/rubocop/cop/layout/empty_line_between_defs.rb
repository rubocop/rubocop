# frozen_string_literal: true

module RuboCop
  module Cop
    module Layout
      # Checks whether class/module/method definitions are
      # separated by one or more empty lines.
      #
      # `NumberOfEmptyLines` can be an integer (default is 1) or
      # an array (e.g. [1, 2]) to specify a minimum and maximum
      # number of empty lines permitted.
      #
      # `AllowAdjacentOneLineDefs` configures whether adjacent
      # one-line definitions are considered an offense.
      #
      # @example EmptyLineBetweenMethodDefs: true (default)
      #   # checks for empty lines between method definitions.
      #
      #   # bad
      #   def a
      #   end
      #   def b
      #   end
      #
      #   # good
      #   def a
      #   end
      #
      #   def b
      #   end
      #
      # @example EmptyLineBetweenClassDefs: true (default)
      #   # checks for empty lines between class definitions.
      #
      #   # bad
      #   class A
      #   end
      #   class B
      #   end
      #   def b
      #   end
      #
      #   # good
      #   class A
      #   end
      #
      #   class B
      #   end
      #
      #   def b
      #   end
      #
      # @example EmptyLineBetweenModuleDefs: true (default)
      #   # checks for empty lines between module definitions.
      #
      #   # bad
      #   module A
      #   end
      #   module B
      #   end
      #   def b
      #   end
      #
      #   # good
      #   module A
      #   end
      #
      #   module B
      #   end
      #
      #   def b
      #   end
      #
      # @example AllowAdjacentOneLineDefs: true (default)
      #
      #   # good
      #   class ErrorA < BaseError; end
      #   class ErrorB < BaseError; end
      #
      #   # good
      #   class ErrorA < BaseError; end
      #
      #   class ErrorB < BaseError; end
      #
      #   # good - DefLikeMacros: [memoize]
      #   memoize :attribute_a
      #   memoize :attribute_b
      #
      #   # good
      #   memoize :attribute_a
      #
      #   memoize :attribute_b
      #
      # @example AllowAdjacentOneLineDefs: false
      #
      #   # bad
      #   class ErrorA < BaseError; end
      #   class ErrorB < BaseError; end
      #
      #   # good
      #   class ErrorA < BaseError; end
      #
      #   class ErrorB < BaseError; end
      #
      #   # bad - DefLikeMacros: [memoize]
      #   memoize :attribute_a
      #   memoize :attribute_b
      #
      #   # good
      #   memoize :attribute_a
      #
      #   memoize :attribute_b
      #
      #   # bad
      #   def foo
      #   end
      #   do_something
      #   def bar
      #   end
      #
      #   # good
      #   def foo
      #   end
      #
      #   do_something
      #
      #   def bar
      #   end
      #
      #   # good - the call is attached to one of the definitions
      #   def foo
      #   end
      #   do_something
      #
      #   def bar
      #   end
      #
      class EmptyLineBetweenDefs < Base
        include RangeHelp
        extend AutoCorrector

        MSG = 'Expected %<expected>s between %<type>s definitions; found %<actual>d.'
        SANDWICHED_CALL_MSG =
          'Expected %<expected>s between the definition and the method call; found %<actual>d.'

        ALIAS_METHOD_NAMES = %i[alias alias_method].freeze
        VISIBILITY_MODIFIERS = %i[
          private public protected module_function
          private_class_method public_class_method private_constant public_constant
        ].freeze

        def self.autocorrect_incompatible_with
          [Layout::EmptyLines]
        end

        # We operate on `begin` nodes, instead of using `OnMethodDef`,
        # so that we can walk over pairs of consecutive nodes and
        # efficiently access a node's predecessor; #prev_node ends up
        # doing a linear scan over siblings, so we don't want to call
        # it on each def.
        def on_begin(node)
          node.children.each_cons(2) do |prev, n|
            nodes = [prev, n]
            check_defs(nodes) if nodes.all? { |def_candidate| candidate?(def_candidate) }
          end

          check_sandwiched_calls(node)
        end

        def check_sandwiched_calls(node)
          node.children.each_cons(3) do |left, middle, right|
            next unless sandwiched_call?(middle) && candidate?(left) && candidate?(right)
            next unless no_empty_lines_around?(left, middle, right)

            check_sandwiched_call_boundary(left, middle)
            check_sandwiched_call_boundary(middle, right)
          end
        end

        def check_defs(nodes)
          count = blank_lines_count_between(*nodes)

          return if line_count_allowed?(count)
          return if multiple_blank_lines_groups?(*nodes)
          return if nodes.all?(&:single_line?) && cop_config['AllowAdjacentOneLineDefs']

          correction_node = nodes.last

          location = def_location(correction_node)
          add_offense(location, message: message(correction_node, count: count)) do |corrector|
            autocorrect(corrector, *nodes, count)
          end
        end

        def check_sandwiched_call_boundary(first_node, second_node)
          return if line_count_allowed?(0)
          return if adjacent_one_line_defs_allowed?(first_node, second_node)

          location = def_location(second_node)
          message = format(SANDWICHED_CALL_MSG, expected: expected_lines, actual: 0)

          add_offense(location, message: message) do |corrector|
            autocorrect(corrector, first_node, second_node, 0)
          end
        end

        def autocorrect(corrector, prev_def, node, count)
          # finds position of first newline
          end_pos = end_loc(prev_def).end_pos
          source_buffer = end_loc(prev_def).source_buffer
          newline_pos = source_buffer.source.index("\n", end_pos)

          # Handle the case when multiple one-liners are on the same line.
          begin_pos = node.source_range.begin_pos
          newline_pos = begin_pos - 1 if newline_pos > begin_pos

          if count > maximum_empty_lines
            autocorrect_remove_lines(corrector, newline_pos, count)
          else
            autocorrect_insert_lines(corrector, newline_pos, count)
          end
        end

        private

        def def_location(correction_node)
          if correction_node.any_block_type?
            correction_node.source_range.join(correction_node.children.first.source_range)
          elsif correction_node.call_type?
            correction_node.source_range
          else
            correction_node.loc.keyword.join(correction_node.loc.name)
          end
        end

        def candidate?(node)
          return false unless node

          method_candidate?(node) || class_candidate?(node) || module_candidate?(node) ||
            macro_candidate?(node)
        end

        def sandwiched_call?(node)
          return false if candidate?(node)
          return false unless node.call_type? || (node.any_block_type? && node.send_node.call_type?)

          node = node.send_node if node.any_block_type?
          method_name = node.method_name
          !ALIAS_METHOD_NAMES.include?(method_name) && !VISIBILITY_MODIFIERS.include?(method_name)
        end

        # An empty line on one side shows which definition the call belongs to,
        # e.g. `sig { void }` above a method or `memoize :foo` below one.
        def no_empty_lines_around?(left, call, right)
          blank_lines_count_between(left, call).zero? &&
            blank_lines_count_between(call, right).zero?
        end

        def adjacent_one_line_defs_allowed?(first_node, second_node)
          return false unless cop_config['AllowAdjacentOneLineDefs']

          first_node.single_line? && second_node.single_line?
        end

        def empty_line_between_macros
          @empty_line_between_macros ||= cop_config.fetch('DefLikeMacros', []).map(&:to_sym).freeze
        end

        def macro_candidate?(node)
          macro_candidate = if node.any_block_type?
                              node.send_node
                            elsif node.send_type?
                              node
                            end
          return false unless macro_candidate

          empty_line_between_macros.include?(macro_candidate.method_name) && macro_candidate.macro?
        end

        def method_candidate?(node)
          cop_config['EmptyLineBetweenMethodDefs'] && node.any_def_type?
        end

        def class_candidate?(node)
          cop_config['EmptyLineBetweenClassDefs'] && node.class_type?
        end

        def module_candidate?(node)
          cop_config['EmptyLineBetweenModuleDefs'] && node.module_type?
        end

        def message(node, count: nil)
          type = node_type(node)

          format(MSG, type: type, expected: expected_lines, actual: count)
        end

        def expected_lines
          if allowance_range?
            "#{minimum_empty_lines..maximum_empty_lines} empty lines"
          else
            lines = maximum_empty_lines == 1 ? 'line' : 'lines'
            "#{maximum_empty_lines} empty #{lines}"
          end
        end

        def multiple_blank_lines_groups?(first_def_node, second_def_node)
          lines = lines_between_defs(first_def_node, second_def_node)
          blank_start = lines.each_index.select { |i| lines[i].blank? }.max
          non_blank_end = lines.each_index.reject { |i| lines[i].blank? }.min
          return false if blank_start.nil? || non_blank_end.nil?

          blank_start > non_blank_end
        end

        def line_count_allowed?(count)
          (minimum_empty_lines..maximum_empty_lines).cover?(count)
        end

        def blank_lines_count_between(first_def_node, second_def_node)
          lines_between_defs(first_def_node, second_def_node).count(&:blank?)
        end

        def minimum_empty_lines
          Array(cop_config['NumberOfEmptyLines']).first
        end

        def maximum_empty_lines
          Array(cop_config['NumberOfEmptyLines']).last
        end

        def lines_between_defs(first_def_node, second_def_node)
          begin_line_num = def_end(first_def_node)
          end_line_num = def_start(second_def_node) - 2
          return [] if end_line_num.negative?

          processed_source.lines[begin_line_num..end_line_num]
        end

        def def_start(node)
          node = node.send_node if node.any_block_type?

          if node.call_type?
            node.source_range.line
          else
            node.loc.keyword.line
          end
        end

        def def_end(node)
          end_loc(node).line
        end

        def end_loc(node)
          end_location = node.source_range.end
          trailing_heredoc_end(node, end_location) || end_location
        end

        # For an endless method whose body is a heredoc (e.g. `def a = <<~TEXT`), the
        # node's source range ends at the heredoc opening line, before the heredoc body.
        # Use the heredoc's closing delimiter so the def's real end is located after the
        # heredoc and blank-line insertion does not land inside the heredoc body.
        def trailing_heredoc_end(node, end_location)
          heredocs = node.each_descendant(:any_str).select(&:heredoc?)
          return if heredocs.empty?

          heredoc_end = heredocs.map { |heredoc| heredoc.loc.heredoc_end }.max_by(&:end_pos)
          heredoc_end if heredoc_end.end_pos > end_location.end_pos
        end

        def autocorrect_remove_lines(corrector, newline_pos, count)
          difference = count - maximum_empty_lines
          range_to_remove = range_between(newline_pos, newline_pos + difference)

          corrector.remove(range_to_remove)
        end

        def autocorrect_insert_lines(corrector, newline_pos, count)
          difference = minimum_empty_lines - count
          where_to_insert = range_between(newline_pos, newline_pos + 1)

          corrector.insert_after(where_to_insert, "\n" * difference)
        end

        def node_type(node)
          case node.type
          when :def, :defs
            :method
          when :numblock, :itblock
            :block
          else
            node.type
          end
        end

        def allowance_range?
          minimum_empty_lines != maximum_empty_lines
        end
      end
    end
  end
end
