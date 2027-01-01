# frozen_string_literal: true

module RuboCop
  module Cop
    # Common functionality for checking whether an AST node/token is aligned
    # with something on a preceding or following line
    # rubocop:disable-next Metrics/ModuleLength
    module PrecedingFollowingAlignment
      # Tokens that end with an `=`, as well as `<<`, that can be aligned together:
      # `=`, `==`, `===`, `!=`, `<=`, `>=`, `<<` and operator assignment (`+=`, etc).
      ASSIGNMENT_OR_COMPARISON_TOKENS = %i[tEQL tEQ tEQQ tNEQ tLEQ tGEQ tOP_ASGN tLSHFT].freeze

      NUMERIC_TOKENS = %i[tINTEGER tFLOAT tRATIONAL tIMAGINARY].freeze
      NUMERIC_OPERATORS = (ASSIGNMENT_OR_COMPARISON_TOKENS + %i[
        tLT tGT tCMP tPLUS tMINUS tSTAR2 tDIVIDE tPERCENT tPOW tRSHFT tAMPER2 tPIPE tCARET
      ]).freeze

      private

      def allow_for_alignment?
        cop_config['AllowForAlignment']
      end

      def aligned_with_something?(range)
        aligned_with_adjacent_line?(range, method(:aligned_token?))
      end

      def right_aligned_number?(token)
        return false unless NUMERIC_TOKENS.include?(token.type)

        group = alignment_lines(token.line)
        @aligned_numbers ||= {}.compare_by_identity
        numbers = @aligned_numbers[group] ||= right_aligned_numbers(group)
        numbers.include?(token)
      end

      # A run of padded numbers needs a wider number with just one space after
      # the same operator. An intervening statement or different right edge ends the run.
      def right_aligned_numbers(lines)
        aligned = Set.new
        numeric_columns(lines).each_value do |entries|
          entries.chunk_while { |a, b| a.first + 1 == b.first }.each do |run|
            next unless run.any?(&:last)

            run.each { |_, token, _| aligned << token }
          end
        end
        aligned
      end

      def numeric_columns(lines)
        columns = Hash.new { |hash, column| hash[column] = [] }
        lines.each_with_index do |line, index|
          tokens_by_line[line]&.each_cons(2) do |operator, token|
            column = numeric_column(operator, token)
            next unless column

            single_space = token.begin_pos == operator.end_pos + 1
            columns[column] << [index, token, single_space]
          end
        end
        columns
      end

      def numeric_column(operator, token)
        return unless NUMERIC_TOKENS.include?(token.type)
        return unless NUMERIC_OPERATORS.include?(operator.type)

        [operator.type, operator.text, operator.column, token.pos.last_column]
      end

      def tokens_by_line
        @tokens_by_line ||= processed_source.tokens.group_by(&:line)
      end

      def aligned_with_operator?(range)
        aligned_with_adjacent_line?(range, method(:aligned_operator?))
      end

      # Allows alignment with a preceding operator that ends with an `=`,
      # including assignment and comparison operators.
      def aligned_with_preceding_equals_operator(token)
        preceding_line_range = token.line.downto(1)

        aligned_with_equals_sign(token, preceding_line_range)
      end

      # Allows alignment with a subsequent operator that ends with an `=`,
      # including assignment and comparison operators.
      def aligned_with_subsequent_equals_operator(token)
        subsequent_line_range = token.line.upto(processed_source.lines.length)

        aligned_with_equals_sign(token, subsequent_line_range)
      end

      def aligned_with_adjacent_line?(range, predicate)
        # minus 2 because node.loc.line is zero-based
        pre  = (range.line - 2).downto(0)
        post = range.line.upto(processed_source.lines.size - 1)

        aligned_with_any_line_range?([pre, post], range, &predicate)
      end

      def aligned_with_any_line_range?(line_ranges, range, &predicate)
        return true if aligned_with_any_line?(line_ranges, range, &predicate)

        # If no aligned token was found, search for an aligned token on the
        # nearest line with the same indentation as the checked line.
        base_indentation = processed_source.lines[range.line - 1] =~ /\S/

        aligned_with_any_line?(line_ranges, range, base_indentation, &predicate)
      end

      def aligned_with_any_line?(line_ranges, range, indent = nil, &predicate)
        line_ranges.any? { |line_nos| aligned_with_line?(line_nos, range, indent, &predicate) }
      end

      def aligned_with_line?(line_nos, range, indent = nil)
        line_nos.each do |lineno|
          next if aligned_comment_lines.include?(lineno + 1)

          line = processed_source.lines[lineno]
          index = line =~ /\S/
          next unless index

          if indent
            # When searching for the nearest line with the same indentation,
            # more deeply indented lines are nested content of the current group
            # and are skipped, but a less deeply indented line ends the enclosing block:
            # an alignment anchor beyond it would be coincidental.
            break if index < indent
            next if index > indent
          end

          return yield(range, line, lineno + 1)
        end
        false
      end

      def aligned_comment_lines
        @aligned_comment_lines ||=
          processed_source.comments.map(&:loc).select do |r|
            begins_its_line?(r.expression)
          end.map(&:line)
      end

      def aligned_token?(range, line, lineno)
        aligned_words?(range, line) || aligned_equals_operator?(range, lineno)
      end

      def aligned_operator?(range, line, lineno)
        aligned_identical?(range, line) || aligned_equals_operator?(range, lineno)
      end

      def aligned_words?(range, line)
        left_edge = range.column
        return true if /\s\S/.match?(line[left_edge - 1, 2])

        token = range.source
        token == line[left_edge, token.length]
      end

      def aligned_equals_operator?(range, lineno)
        # Check that the operator is aligned with a previous assignment or comparison operator
        # ie. an equals sign, an operator assignment (eg. `+=`), a comparison (`==`, `<=`, etc.).
        # Since append operators (`<<`) are a type of assignment, they are allowed as well,
        # despite not ending with a literal equals character.
        line_range = processed_source.buffer.line_range(lineno)
        return false unless line_range

        # Find the specific token to avoid matching up to operators inside strings
        operator_token = processed_source.tokens_within(line_range).detect do |token|
          ASSIGNMENT_OR_COMPARISON_TOKENS.include?(token.type)
        end

        aligned_with_preceding_equals?(range, operator_token) ||
          aligned_with_append_operator?(range, operator_token)
      end

      def aligned_with_preceding_equals?(range, token)
        return false unless token

        range.source[-1] == '=' && range.last_column == token.pos.last_column
      end

      def aligned_with_append_operator?(range, token)
        return false unless token

        ((range.source == '<<' && token.equal_sign?) ||
          (range.source[-1] == '=' && token.type == :tLSHFT)) &&
          token && range.last_column == token.pos.last_column
      end

      def aligned_identical?(range, line)
        range.source == line[range.column, range.size]
      end

      def aligned_with_equals_sign(token, line_range)
        token_line_indent    = processed_source.line_indentation(token.line)
        assignment_lines     = relevant_assignment_lines(line_range)
        relevant_line_number = assignment_lines[1]

        return :none unless relevant_line_number

        relevant_indent = processed_source.line_indentation(relevant_line_number)

        return :none if relevant_indent < token_line_indent
        return :none unless processed_source.lines[relevant_line_number - 1]

        aligned_equals_operator?(token.pos, relevant_line_number) ? :yes : :no
      end

      def assignment_lines
        @assignment_lines ||= assignment_tokens.map(&:line)
      end

      def assignment_tokens
        @assignment_tokens ||= begin
          tokens = processed_source.tokens.select(&:equal_sign?)

          # We don't want to operate on equals signs which are part of an `optarg` in a
          # method definition, or the separator of an endless method definition.
          # For example (the equals sign to ignore is highlighted with ^):
          #     def method(optarg = default_val); end
          #                       ^
          #     def method = foo
          #                ^
          tokens = remove_equals_in_def(tokens, processed_source)

          # Only attempt to align the first = on each line. An `=` that comes after a comparison
          # on its line is left out as well: whether a line is aligned is judged by its first
          # assignment or comparison operator, so such an `=` could never be found aligned
          # and `Layout/SpaceAroundOperators` would keep undoing the padding added for it.
          Set.new(tokens.uniq(&:line).select do |token|
            first_operator_on_line(token.line).equal?(token)
          end)
        end
      end

      # rubocop:disable Metrics/AbcSize, Metrics/CyclomaticComplexity
      # rubocop:disable Metrics/PerceivedComplexity, Metrics/MethodLength
      def relevant_assignment_lines(line_range)
        relevant_lines(line_range, interrupting_operator_lines) do |line_number|
          assignment_lines.include?(line_number)
        end
      end

      def interrupting_operator_lines
        @interrupting_operator_lines ||=
          processed_source.tokens.each_with_object(Set.new) do |token, lines|
            next unless ASSIGNMENT_OR_COMPARISON_TOKENS.include?(token.type)

            lines << token.line unless assignment_lines.include?(token.line)
          end
      end

      def alignment_lines(line_number)
        @alignment_lines_by_line ||= {}
        return @alignment_lines_by_line[line_number] if @alignment_lines_by_line.key?(line_number)

        lines = alignment_line_ranges(line_number).flatten.uniq.sort.freeze

        lines.each { |line| @alignment_lines_by_line[line] = lines }
      end

      def alignment_line_ranges(line_number)
        last_line = processed_source.lines.length

        [
          relevant_lines(line_number.downto(1), definition_boundary_lines) do |line|
            !aligned_comment_lines.include?(line)
          end,
          relevant_lines(line_number.upto(last_line), definition_boundary_lines) do |line|
            !aligned_comment_lines.include?(line)
          end
        ]
      end

      def definition_boundary_lines
        @definition_boundary_lines ||= begin
          nodes = processed_source.ast&.each_node(:any_def) || []

          nodes.each_with_object(Set.new) do |node, lines|
            lines << node.first_line << node.last_line
          end
        end
      end

      def relevant_lines(line_range, boundary_lines = [])
        result                        = []
        original_line                 = line_range.first
        original_line_indent          = processed_source.line_indentation(original_line)
        relevant_line_indent_at_level = true

        line_range.each do |line_number|
          current_line_indent = processed_source.line_indentation(line_number)
          blank_line          = processed_source.lines[line_number - 1].blank?

          if (line_number != original_line && boundary_lines.include?(line_number)) ||
             (current_line_indent < original_line_indent && !blank_line) ||
             (relevant_line_indent_at_level && blank_line)
            break
          end

          result << line_number if yield(line_number) &&
                                   current_line_indent == original_line_indent

          unless blank_line
            relevant_line_indent_at_level = current_line_indent == original_line_indent
          end
        end

        result
      end
      # rubocop:enable Metrics/AbcSize, Metrics/CyclomaticComplexity
      # rubocop:enable Metrics/PerceivedComplexity, Metrics/MethodLength

      def remove_equals_in_def(asgn_tokens, processed_source)
        nodes = processed_source.ast.each_node(:optarg, :def)
        eqls_to_ignore = nodes.with_object([]) do |node, arr|
          loc = if node.def_type?
                  node.loc.assignment if node.endless?
                else
                  node.loc.operator
                end
          arr << loc.begin_pos if loc
        end

        asgn_tokens.reject { |t| eqls_to_ignore.include?(t.begin_pos) }
      end

      def first_operator_on_line(line)
        @first_operator_by_line ||= processed_source.tokens.each_with_object({}) do |token, by_line|
          next unless ASSIGNMENT_OR_COMPARISON_TOKENS.include?(token.type)

          by_line[token.line] ||= token
        end

        @first_operator_by_line[line]
      end
    end
  end
end
