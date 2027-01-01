# frozen_string_literal: true

require 'uri'

module RuboCop
  module Cop
    module Layout
      # Checks the length of lines in the source code.
      # The maximum length is configurable.
      # The tab size is configured in the `IndentationWidth`
      # of the `Layout/IndentationStyle` cop.
      # It also ignores a shebang line by default.
      #
      # This cop has some autocorrection capabilities.
      # It can programmatically shorten certain long lines by
      # inserting line breaks into expressions that can be safely
      # split across lines. These include arrays, hashes, and
      # method calls with argument lists.
      #
      # If autocorrection is enabled, the following cops
      # are recommended to further format the broken lines.
      # (Many of these are enabled by default.)
      #
      # * `Layout/ArgumentAlignment`
      # * `Layout/ArrayAlignment`
      # * `Layout/BlockAlignment`
      # * `Layout/BlockEndNewline`
      # * `Layout/ClosingParenthesisIndentation`
      # * `Layout/FirstArgumentIndentation`
      # * `Layout/FirstArrayElementIndentation`
      # * `Layout/FirstHashElementIndentation`
      # * `Layout/FirstParameterIndentation`
      # * `Layout/HashAlignment`
      # * `Layout/IndentationWidth`
      # * `Layout/MultilineArrayLineBreaks`
      # * `Layout/MultilineBlockLayout`
      # * `Layout/MultilineHashBraceLayout`
      # * `Layout/MultilineHashKeyLineBreaks`
      # * `Layout/MultilineMethodArgumentLineBreaks`
      # * `Layout/MultilineMethodParameterLineBreaks`
      # * `Layout/ParameterAlignment`
      # * `Style/BlockDelimiters`
      #
      # Together, these cops will pretty print hashes, arrays,
      # method calls, etc. For example, let's say the max columns
      # is 25:
      #
      # @example
      #
      #   # bad
      #   {foo: "0000000000", bar: "0000000000", baz: "0000000000"}
      #
      #   # good
      #   {foo: "0000000000",
      #   bar: "0000000000", baz: "0000000000"}
      #
      #   # good (with recommended cops enabled)
      #   {
      #     foo: "0000000000",
      #     bar: "0000000000",
      #     baz: "0000000000",
      #   }
      class LineLength < Base # rubocop:disable Metrics/ClassLength
        include CheckLineBreakable
        include AllowedPattern
        include RangeHelp
        include LineLengthHelp
        include EndlessMethodRewriter
        extend AutoCorrector

        exclude_limit 'Max'

        MSG = 'Line is too long. [%<length>d/%<max>d]'

        # A trailing backslash, or a trailing unicode, hex, octal, meta or control escape whose
        # payload may be incomplete. An even run of backslashes is complete on its own.
        # Meta and control prefixes chain (`\M-\C-x`, `\c\M-x`), so a whole chain is one escape,
        # and a braced unicode escape may hold several space-separated codepoints.
        ESCAPE_SEQUENCE_TAIL = /
          (?<!\\)(?:\\\\)*
          (
            \\(?:(?:[MC]-|c)\\)*
            (?:u\{[\da-f\x20]*|u[\da-f]{0,4}|x[\da-f]{0,2}|[0-7]{0,3}|[MC]-?|c)?
          )\z
        /xi.freeze

        def self.autocorrect_incompatible_with
          [Style::MethodCallWithArgsParentheses, Style::MethodDefParentheses]
        end

        def on_block(node)
          check_for_breakable_block(node)
        end
        alias on_numblock on_block
        alias on_itblock on_block

        def on_str(node)
          check_for_breakable_str(node)
        end

        def on_dstr(node)
          check_for_breakable_dstr(node)
        end

        def on_potential_breakable_node(node)
          check_for_breakable_node(node)
        end
        alias on_array on_potential_breakable_node
        alias on_hash on_potential_breakable_node
        alias on_send on_potential_breakable_node
        alias on_csend on_potential_breakable_node

        def on_def(node)
          if node.endless?
            track_endless_method(node)
          else
            check_for_breakable_node(node)
          end
        end
        alias on_defs on_def

        def on_new_investigation
          @breakable_range_by_line_index = {}
          @breakable_string_delimiters = {}
          @breakable_strings = {}
          @endless_methods_by_line = {}
          @heredocs = nil
          @heredoc_openers = nil
          @if_unless_modifier_active = nil

          return unless processed_source.raw_source.include?(';')

          check_for_breakable_semicolons(processed_source)
        end

        def on_investigation_end
          processed_source.lines.each_with_index do |line, line_index|
            check_line(line, line_index)
          end
        end

        private

        attr_accessor :breakable_range

        def track_endless_method(node)
          line_index = node.first_line - processed_source.buffer.first_line
          endless_methods_by_line[line_index] = node
        end

        def handle_endless_method_line(line, line_index)
          if require_endless_methods?
            return register_required_endless_method_offense(line, line_index)
          end

          register_endless_method_offense(line, line_index)
        end

        def require_endless_methods?
          config.cop_enabled?('Style/EndlessMethod') &&
            config.for_cop('Style/EndlessMethod')['EnforcedStyle'] == 'require_always'
        end

        def register_endless_method_offense(line, line_index)
          message = format(MSG, length: line_length(line), max: max)
          loc = excess_range(nil, line, line_index)
          node = endless_methods_by_line[line_index]

          add_offense(loc, message: message) do |corrector|
            self.max = line_length(line)

            correct_to_multiline(corrector, node) unless heredoc_body_after_method?(node)
          end
        end

        # The correction puts the body and `end` on lines of their own, which
        # separates an opener before the body, or on the last line, from its
        # heredoc body.
        def heredoc_body_after_method?(node)
          body_begin = node.body.source_range.begin_pos

          heredoc_openers.any? do |opener|
            (opener.line == node.first_line && opener.begin_pos < body_begin) ||
              (opener.line == node.last_line && opener.begin_pos < node.source_range.end_pos)
          end
        end

        def register_required_endless_method_offense(line, line_index)
          node = endless_methods_by_line[line_index]
          loc = excess_range(nil, line, line_index)

          add_offense(loc, message: format(MSG, length: line_length(line), max: max)) do |corrector|
            self.max = line_length(line)

            if correctable_endless_method_block?(node)
              correct_endless_method_block_to_multiline(corrector, node)
            end
          end
        end

        def correctable_endless_method_block?(node)
          block_node = node.body

          block_node&.type?(:any_block) &&
            block_node.braces? &&
            block_node.single_line? &&
            block_node.body &&
            !receiver_contains_heredoc?(block_node)
        end

        def correct_endless_method_block_to_multiline(corrector, node)
          block_node = node.body
          replacement = [
            block_opening_with_do(block_node),
            "#{indent(node, offset: 2)}#{block_node.body.source}",
            "#{indent(node)}end"
          ].join("\n")

          corrector.replace(block_node, replacement)
        end

        def block_opening_with_do(block_node)
          if block_node.send_node.lambda_literal?
            opening = block_node.source_range.with(end_pos: block_node.loc.begin.begin_pos)
            return "#{opening.source.rstrip} do"
          end

          block_arguments = block_node.arguments? ? " #{block_node.arguments.source}" : ''

          "#{block_node.send_node.source} do#{block_arguments}"
        end

        def check_for_breakable_node(node)
          breakable_node = extract_breakable_node(node, max)
          return if breakable_node.nil?
          return if compact_nested_array_break?(node, breakable_node)

          line_index = breakable_node.first_line - 1
          range = breakable_node.source_range

          existing = breakable_range_by_line_index[line_index]
          return if existing || after_heredoc_opener?(range)
          return if deferred_to_if_unless_modifier?(node)

          breakable_range_by_line_index[line_index] = range
        end

        def after_heredoc_opener?(range)
          heredoc_openers.any? do |opener|
            opener.line == range.line && opener.begin_pos < range.begin_pos
          end
        end

        def heredoc_openers
          ast = processed_source.ast
          return [] if ast.nil?

          @heredoc_openers ||= ast.each_node(:any_str).select(&:heredoc?).map(&:source_range)
        end

        def compact_nested_array_break?(node, breakable_node)
          return false if !node.array_type? || !node.square_brackets?
          return false unless breakable_node.equal?(node.children.first)
          return false unless breakable_node.source.start_with?('[')

          compact_array_brackets_enforced?
        end

        def compact_array_brackets_enforced?
          return false unless config.cop_enabled?('Layout/SpaceInsideArrayLiteralBrackets')

          config.for_cop('Layout/SpaceInsideArrayLiteralBrackets')['EnforcedStyle'] == 'compact'
        end

        def check_for_breakable_semicolons(processed_source)
          tokens = processed_source.tokens.select { |t| t.type == :tSEMI }
          tokens.reverse_each do |token|
            range = breakable_range_after_semicolon(token)
            next if range.nil? || after_heredoc_opener?(range)

            breakable_range_by_line_index[range.line - 1] = range
          end
        end

        def check_for_breakable_block(block_node)
          return unless block_node.single_line?

          line_index = block_node.loc.line - 1
          return if breakable_string_delimiters[line_index]

          range = breakable_block_range(block_node)
          pos = range.begin_pos + 1
          range = range_between(pos, pos + 1)
          return if after_heredoc_opener?(range)
          return if deferred_to_if_unless_modifier?(block_node)

          breakable_range_by_line_index[line_index] = range
        end

        # rubocop:disable-next Metrics/AbcSize
        def check_for_breakable_str(node)
          line_index = node.loc.line - 1
          return if breakable_range_by_line_index[line_index]

          return unless breakable_string?(node)
          return unless (delimiter = string_delimiter(node))
          return unless (pos = breakable_string_position(node))
          return if deferred_to_if_unless_modifier?(node)

          breakable_range_by_line_index[line_index] = range_between(pos, pos + 1)
          breakable_string_delimiters[line_index] = delimiter
          breakable_strings[line_index] = node
        end

        def check_for_breakable_dstr(node) # rubocop:disable Metrics/AbcSize
          line_index = node.loc.line - 1
          return if breakable_range_by_line_index[line_index]

          return unless breakable_dstr?(node)
          return unless (delimiter = string_delimiter(node))
          return if deferred_to_if_unless_modifier?(node)

          node.each_child_node(:begin).detect do |begin_node|
            next unless (pos = breakable_dstr_begin_position(begin_node))

            breakable_range_by_line_index[line_index] = range_between(pos, pos + 1)
            breakable_string_delimiters[line_index] = delimiter
          end
        end

        # Defer breaking expressions inside a single-line modifier `if`/`unless` body
        # when `Style/IfUnlessModifier` will expand that modifier on this pass.
        # Lines with comments and breakable expressions in the condition keep the
        # existing path.
        def deferred_to_if_unless_modifier?(node)
          return false unless if_unless_modifier_active_for_file?

          modifier = enclosing_expandable_modifier_if(node)
          return false unless modifier
          return false if processed_source.line_with_comment?(modifier.first_line)

          if_unless_modifier_enabled_at_line?(modifier.first_line)
        end

        def enclosing_expandable_modifier_if(node)
          modifier = node.each_ancestor(:if).to_a.reverse_each.find do |anc|
            anc.modifier_form? && anc.single_line?
          end
          return unless modifier&.body && within_node?(node, modifier.body)
          return if skipped_by_if_unless_modifier?(modifier)

          modifier
        end

        def within_node?(node, container)
          node.equal?(container) || container.source_range.contains?(node.source_range)
        end

        def skipped_by_if_unless_modifier?(modifier)
          (modifier.body.any_def_type? && modifier.body.endless?) ||
            modifier.each_ancestor(:dstr).any? ||
            modifier.condition.each_node(:defined?, :any_match_pattern).any? ||
            another_statement_on_same_line?(modifier) ||
            another_modifier_if_on_same_line?(modifier)
        end

        def another_statement_on_same_line?(node)
          line_no = node.source_range.last_line
          while node && !node.begin_type?
            index = node.sibling_index
            node = node.parent
          end

          return false unless node

          sibling_on_line?(node.children[index + 1], line_no) ||
            (index.positive? && sibling_on_line?(node.children[index - 1], line_no))
        end

        def sibling_on_line?(sibling, line_no)
          sibling && sibling.source_range.first_line == line_no
        end

        def another_modifier_if_on_same_line?(modifier)
          line = modifier.first_line
          processed_source.ast.each_node(:if).any? do |other|
            !other.equal?(modifier) && other.modifier_form? && other.first_line == line &&
              !modifier.source_range.contains?(other.source_range)
          end
        end

        def if_unless_modifier_enabled_at_line?(line_number)
          return true if @options[:ignore_disable_comments]

          processed_source.comment_config.cop_enabled_at_line?(
            'Style/IfUnlessModifier', line_number
          )
        end

        def if_unless_modifier_active_for_file?
          return @if_unless_modifier_active unless @if_unless_modifier_active.nil?

          @if_unless_modifier_active = compute_if_unless_modifier_active_for_file?
        end

        def compute_if_unless_modifier_active_for_file?
          return false unless autocorrect? && !disable_uncorrectable?
          return false unless if_unless_modifier_enabled?

          cop = Style::IfUnlessModifier.new(config, @options)
          cop.autocorrect_enabled? &&
            cop.relevant_file?(processed_source.file_path || AST::ProcessedSource::STRING_SOURCE_NAME)
        end

        def if_unless_modifier_enabled?
          return false unless if_unless_modifier_selected_by_options?

          config.cop_enabled?('Style/IfUnlessModifier') ||
            @options[:only]&.include?('Style/IfUnlessModifier')
        end

        def if_unless_modifier_selected_by_options?
          badge = Badge.parse('Style/IfUnlessModifier')
          return false if @options[:except]&.any? && badge.match_name?(@options[:except])
          return true unless @options[:only]&.any?

          badge.match_name?(@options[:only])
        end

        def breakable_string?(node)
          allow_string_split? &&
            node.single_line? &&
            !node.heredoc? &&
            # TODO: strings inside hashes, kwargs and arrays are currently ignored,
            # but could be considered in the future
            !node.parent&.type?(:pair, :kwoptarg, :array) &&
            !after_heredoc_opener?(node.source_range)
        end

        def breakable_block_range(block_node)
          if block_node.arguments? && !block_node.lambda?
            block_node.arguments.loc.end
          else
            block_node.braces? ? block_node.loc.begin : block_node.loc.begin.adjust(begin_pos: 1)
          end
        end

        def breakable_range_after_semicolon(semicolon_token)
          range = semicolon_token.pos
          end_pos = range.end_pos
          next_range = range_between(end_pos, end_pos + 1)
          return nil unless same_line?(next_range, range)

          next_char = next_range.source
          return nil if /[\r\n]/.match?(next_char)
          return nil if next_char == ';'

          next_range
        end

        def breakable_string_position(node)
          source_range = node.source_range
          return if source_range.last_column < max
          return unless (pos = breakable_string_range(node))

          content_begin_pos = node.loc?(:begin) ? node.loc.begin.end_pos : source_range.begin_pos
          if blank_left_part?(node, content_begin_pos, pos)
            pos = breakable_string_range_at_limit(source_range)
          end
          pos.end_pos if pos && leaves_two_parts?(node, content_begin_pos, pos)
        end

        def leaves_two_parts?(node, content_begin_pos, pos)
          pos.end_pos > content_begin_pos && !blank_rest?(node, pos.end_pos)
        end

        def blank_left_part?(node, content_begin_pos, pos)
          return false unless pos.end_pos > content_begin_pos
          return false unless starts_after_quote?(node)

          blank_between?(content_begin_pos, pos.end_pos)
        end

        def starts_after_quote?(node)
          return true if node.loc?(:begin)

          quote = node.parent&.loc&.begin if node.parent&.dstr_type?
          quote ? quote.end_pos == node.source_range.begin_pos : false
        end

        def blank_between?(begin_pos, end_pos)
          range_between(begin_pos, end_pos).source.strip.empty?
        end

        # Locate where to break a string that is too long, ensuring that escape characters
        # are not bisected.
        # If the string contains spaces, use them to determine a place for a clean break;
        # otherwise, the string will be broken at the line length limit.
        def breakable_string_range(node)
          source_range = node.source_range
          relevant_substr = largest_possible_string(node)

          if (space_pos = breakable_space_position(node, relevant_substr))
            # A space can separate codepoints inside a braced unicode escape.
            escape_pos = escape_sequence_start(relevant_substr[0..space_pos])
            source_range.resize(escape_pos || (space_pos + 1))
          elsif (escape_pos = escape_sequence_start(relevant_substr))
            source_range.resize(escape_pos)
          else
            breakable_string_range_at_limit(source_range)
          end
        end

        def breakable_space_position(node, substr)
          limit = string_content_length(node) - 1
          space_pos = space_before_word(node, substr.length - 1)
          space_pos = space_before_word(node, limit - 1) if space_pos && space_pos + 1 > limit
          space_pos
        end

        def space_before_word(node, max_pos)
          return if max_pos.negative?

          node.source.rindex(/\s(?=\S)/, max_pos)
        end

        def escape_sequence_start(text)
          text.match(ESCAPE_SEQUENCE_TAIL)&.begin(1)
        end

        def breakable_string_range_at_limit(source_range)
          adjustment = max - source_range.last_column - 3
          return if adjustment.abs > source_range.size

          cut = source_range.adjust(end_pos: adjustment)
          cut = cut.resize(size_before_whitespace_run(source_range.source, cut.size))
          escape_pos = escape_sequence_start(cut.source)

          escape_pos ? source_range.resize(escape_pos) : cut
        end

        def size_before_whitespace_run(text, size)
          return size if size.zero?
          return size unless text[size]&.match?(/\s/)

          text.rindex(/\S/, size - 1) || size
        end

        def blank_rest?(node, break_pos)
          offset = break_pos - node.source_range.begin_pos

          node.source[offset...string_content_length(node)].strip.empty?
        end

        def string_content_length(node)
          content_end = node.loc?(:end) ? node.loc.end.begin_pos : node.source_range.end_pos

          content_end - node.source_range.begin_pos
        end

        def breakable_dstr_begin_position(node)
          source_range = node.source_range
          return unless source_range.column < max && source_range.last_column >= max
          return if opens_string?(node)

          source_range.begin_pos
        end

        def opens_string?(begin_node)
          quote = begin_node.parent.loc.begin

          return false unless quote

          blank_between?(quote.end_pos, begin_node.source_range.begin_pos)
        end

        def breakable_range_by_line_index
          @breakable_range_by_line_index ||= {}
        end

        def endless_methods_by_line
          @endless_methods_by_line ||= {}
        end

        def breakable_string_delimiters
          @breakable_string_delimiters ||= {}
        end

        def breakable_strings
          @breakable_strings ||= {}
        end

        def heredocs
          @heredocs ||= extract_heredocs(processed_source.ast)
        end

        def highlight_start(line)
          # TODO: The max with 0 is a quick fix to avoid crashes when a line
          # begins with many tabs, but getting a correct highlighting range
          # when tabs are used for indentation doesn't work currently.
          [max - indentation_difference(line), 0].max
        end

        # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity
        def check_line(line, line_index)
          return if line_length(line) <= max
          return if allowed_line?(line, line_index)

          if endless_methods_by_line.key?(line_index)
            return handle_endless_method_line(line, line_index)
          end

          if allow_rbs_inline_annotation? && rbs_inline_annotation_on_source_line?(line_index)
            return
          end

          if allow_cop_directives? && directive_on_source_line?(line_index)
            return check_directive_line(line, line_index)
          end
          return check_line_for_exemptions(line, line_index) if allow_uri? || allow_qualified_name?

          register_offense(excess_range(nil, line, line_index), line, line_index)
        end

        def allowed_line?(line, line_index)
          matches_allowed_pattern?(line) ||
            shebang?(line, line_index) ||
            (heredocs && line_in_permitted_heredoc?(line_index.succ))
        end

        def shebang?(line, line_index)
          line_index.zero? && line.start_with?('#!')
        end

        def register_offense(loc, line, line_index, length: line_length(line))
          message = format(MSG, length: length, max: max)

          self.breakable_range = breakable_range_by_line_index[line_index]

          add_offense(loc, message: message) do |corrector|
            self.max = line_length(line)

            insertion = if (delimiter = breakable_string_delimiters[line_index])
                          [delimiter, " \\\n", delimiter].join
                        else
                          "\n"
                        end

            break_ranges(line_index).each do |range|
              corrector.insert_before(range, insertion)
            end
          end
        end

        def break_ranges(line_index)
          return [] if breakable_range.nil?
          return [breakable_range] unless (node = breakable_strings[line_index])&.loc?(:end)

          string_break_ranges(node, breakable_string_delimiters[line_index])
        end

        def string_break_ranges(node, delimiter)
          ranges = [breakable_range]
          pos = breakable_range.begin_pos

          while (pos = next_string_break_position(node, pos, delimiter))
            ranges << range_between(pos, pos + 1)
          end

          ranges
        end

        def next_string_break_position(node, pos, delimiter)
          rest = parse("#{delimiter}#{node.source_range.with(begin_pos: pos).source}").ast
          return unless rest&.str_type?
          return unless (rest_pos = breakable_string_position(rest))

          pos + rest_pos - delimiter.length
        end

        def excess_range(uri_range, line, line_index)
          excessive_position = if uri_range && uri_range.begin < max
                                 uri_range.end
                               else
                                 highlight_start(line)
                               end

          source_range(processed_source.buffer, line_index + 1,
                       excessive_position...(line_length(line)))
        end

        def max
          cop_config['Max']
        end
        alias max_line_length max

        def allowed_heredoc
          cop_config['AllowHeredoc']
        end

        def allow_string_split?
          cop_config['SplitStrings']
        end

        def extract_heredocs(ast)
          return [] unless ast

          ast.each_node(:any_str).select(&:heredoc?).map do |node|
            body = node.location.heredoc_body
            delimiter = node.location.heredoc_end.source.strip
            [body.first_line...body.last_line, delimiter]
          end
        end

        def line_in_permitted_heredoc?(line_number)
          return false unless allowed_heredoc

          heredocs.any? do |range, delimiter|
            range.cover?(line_number) &&
              (allowed_heredoc == true || allowed_heredoc.include?(delimiter))
          end
        end

        def receiver_contains_heredoc?(node)
          return false unless (receiver = node.receiver)
          return true if receiver.any_str_type? && receiver.heredoc?

          receiver.each_descendant(:any_str).any?(&:heredoc?)
        end

        def check_directive_line(line, line_index)
          length_without_directive = line_length_without_directive(line)
          return if length_without_directive <= max

          range = max..(length_without_directive - 1)
          register_offense(
            source_range(
              processed_source.buffer,
              line_index + 1,
              range
            ),
            line,
            line_index,
            length: length_without_directive
          )
        end

        def check_line_for_exemptions(line, line_index)
          uri_range            = range_if_applicable(line, :uri)
          qualified_name_range = range_if_applicable(line, :qualified_name)

          return if allowed_combination?(line, uri_range, qualified_name_range)

          range = uri_range || qualified_name_range
          register_offense(excess_range(range, line, line_index), line, line_index)
        end

        def range_if_applicable(line, type)
          return unless type == :uri ? allow_uri? : allow_qualified_name?

          find_excessive_range(line, type)
        end

        def allowed_combination?(line, uri_range, qualified_name_range)
          if uri_range && qualified_name_range
            allowed_position?(line, uri_range) && allowed_position?(line, qualified_name_range)
          elsif uri_range
            allowed_position?(line, uri_range)
          elsif qualified_name_range
            allowed_position?(line, qualified_name_range)
          else
            false
          end
        end

        def breakable_dstr?(node)
          # If the `dstr` only contains one child, it cannot be broken
          breakable_string?(node) && !node.child_nodes.one?
        end

        def string_delimiter(node)
          delimiter = if node.loc?(:begin)
                        node.loc.begin
                      elsif node.parent&.dstr_type? && node.parent.loc?(:begin)
                        node.parent.loc.begin
                      end&.source

          delimiter if %w[' "].include?(delimiter)
        end

        # Find the largest possible substring of a string node to retain before a break
        def largest_possible_string(node)
          # The maximum allowed length of a string value is:
          # `Max` - end delimiter (quote) - continuation characters (space and slash)
          max_length = max - 3
          # Offset by the string's starting column so the broken line actually fits
          # within `Max`, whatever precedes the string on its line.
          max_length -= node.loc.column

          node.source[0, [max_length, 0].max]
        end
      end
    end
  end
end
