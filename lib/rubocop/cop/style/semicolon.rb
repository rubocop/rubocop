# frozen_string_literal: true

module RuboCop
  module Cop
    module Style
      # Checks for multiple expressions placed on the same line.
      # It also checks for lines terminated with a semicolon.
      # In idiomatic Ruby, each expression should be on its own line
      # for readability.
      #
      # This cop has `AllowAsExpressionSeparator` configuration option.
      # It allows `;` to separate several expressions on the same line.
      #
      # @example
      #   # bad
      #   foo = 1; bar = 2;
      #   baz = 3;
      #
      #   # good
      #   foo = 1
      #   bar = 2
      #   baz = 3
      #
      # @example AllowAsExpressionSeparator: false (default)
      #   # bad
      #   foo = 1; bar = 2
      #
      # @example AllowAsExpressionSeparator: true
      #   # good
      #   foo = 1; bar = 2
      class Semicolon < Base
        include RangeHelp
        extend AutoCorrector

        MSG = 'Do not use semicolons to terminate expressions.'

        def self.autocorrect_incompatible_with
          [Style::MethodCallWithArgsParentheses, Style::SingleLineMethods, Style::SuperWithArgsParentheses]
        end

        def on_new_investigation
          return if processed_source.blank? || !processed_source.raw_source.include?(';')

          check_for_line_terminator_or_opener
        end

        def on_begin(node)
          return if cop_config['AllowAsExpressionSeparator']

          exprs = node.children

          return if exprs.size < 2
          return unless semicolon_within?(node.source_range)

          expressions_per_line(exprs).each do |line, expr_on_line|
            # Every line with more than one expression on it is a
            # potential offense
            next unless expr_on_line.size > 1

            find_semicolon_positions(line) { |pos| register_semicolon(line, pos, true) }
          end
        end

        private

        # Looks the semicolon up in the buffer, which is cheaper than slicing
        # the source of the node: the outermost `begin` spans the whole file.
        def semicolon_within?(range)
          index = range.source_buffer.source.index(';', range.begin_pos)

          !index.nil? && index < range.end_pos
        end

        def check_for_line_terminator_or_opener
          each_semicolon do |line, column, token_before_semicolon|
            register_semicolon(line, column, false, token_before_semicolon)
          end
        end

        def each_semicolon
          tokens_for_lines.each do |line, tokens|
            next unless (semicolon_pos = semicolon_position(tokens))

            after_expr_pos = semicolon_pos == -1 ? -2 : semicolon_pos

            yield line, tokens[semicolon_pos].column, tokens[after_expr_pos]
          end
        end

        def tokens_for_lines
          processed_source.tokens.group_by(&:line)
        end

        # rubocop:disable-next Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity
        def semicolon_position(tokens)
          if tokens.last.semicolon?
            -1
          elsif tokens.first.semicolon? && begins_its_line?(tokens.first.pos)
            0
          elsif exist_semicolon_before_right_curly_brace?(tokens)
            -3
          elsif exist_semicolon_after_left_curly_brace?(tokens) ||
                exist_semicolon_after_left_string_interpolation_brace?(tokens)
            2
          elsif exist_semicolon_after_left_lambda_curly_brace?(tokens)
            3
          elsif exist_semicolon_before_right_string_interpolation_brace?(tokens)
            -4
          end
        end

        def exist_semicolon_before_right_curly_brace?(tokens)
          tokens[-2]&.right_curly_brace? && tokens[-3]&.semicolon?
        end

        def exist_semicolon_after_left_curly_brace?(tokens)
          tokens[1]&.left_curly_brace? && tokens[2]&.semicolon?
        end

        def exist_semicolon_after_left_lambda_curly_brace?(tokens)
          tokens[2]&.type == :tLAMBEG && tokens[3]&.semicolon?
        end

        def exist_semicolon_before_right_string_interpolation_brace?(tokens)
          tokens[-3]&.type == :tSTRING_DEND && tokens[-4]&.semicolon?
        end

        def exist_semicolon_after_left_string_interpolation_brace?(tokens)
          tokens[1]&.type == :tSTRING_DBEG && tokens[2]&.semicolon?
        end

        def register_semicolon(line, column, after_expression, token_before_semicolon = nil)
          range = source_range(processed_source.buffer, line, column)
          return if shadowarg_separators.include?(range)

          add_offense(range) do |corrector|
            if after_expression
              replace_semicolon_with_line_break(corrector, range)
            else
              remove_semicolon(corrector, range, token_before_semicolon)
            end
          end
        end

        def shadowarg_separators
          @shadowarg_separators ||= processed_source.ast.each_descendant(:args).filter_map do |args|
            next unless args.children.last&.shadowarg_type?

            processed_source.tokens_within(args).reverse_each.find(&:semicolon?)&.pos
          end
        end

        def replace_semicolon_with_line_break(corrector, range)
          # Replacing the semicolon with a newline would move the rest of the
          # line into the body of a heredoc opened earlier on that line.
          return if heredoc_opened_before_semicolon?(range)

          corrector.replace(range, "\n")
        end

        def remove_semicolon(corrector, range, token_before_semicolon)
          # Prevents becoming one range instance with subsequent line when endless range
          # without parentheses.
          # See: https://github.com/rubocop/rubocop/issues/10791
          if token_before_semicolon&.regexp_dots?
            node = find_node(range_nodes, token_before_semicolon)
            corrector.wrap(node, '(', ')') if node
          elsif token_before_semicolon&.type == :tLABEL
            parenthesize_arguments(corrector, value_omission_hash(token_before_semicolon))
          end

          corrector.remove(range)
        end

        def heredoc_opened_before_semicolon?(semicolon_range)
          processed_source.ast.each_descendant(:any_str).select(&:heredoc?).any? do |heredoc|
            heredoc.first_line == semicolon_range.line &&
              heredoc.source_range.end_pos <= semicolon_range.begin_pos
          end
        end

        def value_omission_hash(token_before_semicolon)
          find_node(value_omission_pair_nodes, token_before_semicolon)&.parent
        end

        def parenthesize_arguments(corrector, hash_node)
          return unless hash_node

          call = hash_node.parent
          before_arguments = args_begin(call).begin.join(call.first_argument.source_range.begin)

          corrector.replace(before_arguments, '(')
          corrector.insert_after(call.last_argument, ')')
        end

        def expressions_per_line(exprs)
          # create a map matching lines to the number of expressions on them
          exprs_lines = exprs.map(&:last_line)
          exprs_lines.group_by(&:itself)
        end

        def find_semicolon_positions(line)
          # Scan for all the semicolon tokens on the line. Iterating tokens rather
          # than the raw source skips `;` characters inside string/regexp literals.
          processed_source.tokens.each do |token|
            yield token.column if token.line == line && token.semicolon?
          end
        end

        def find_node(nodes, token_before_semicolon)
          nodes.detect do |node|
            node.source_range.overlaps?(token_before_semicolon.pos)
          end
        end

        def range_nodes
          return @range_nodes if instance_variable_defined?(:@range_nodes)

          ast = processed_source.ast
          @range_nodes = ast.range_type? ? [ast] : []
          @range_nodes.concat(ast.each_descendant(:range).to_a)
        end

        def value_omission_pair_nodes
          if instance_variable_defined?(:@value_omission_pair_nodes)
            return @value_omission_pair_nodes
          end

          ast = processed_source.ast
          @value_omission_pair_nodes = ast.each_descendant(:pair).to_a.select(&:value_omission?)
        end
      end
    end
  end
end
