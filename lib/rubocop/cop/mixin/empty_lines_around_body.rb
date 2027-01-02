# frozen_string_literal: true

module RuboCop
  module Cop
    module Layout
      # Common functionality for checking if presence/absence of empty lines
      # around some kind of body matches the configuration.
      module EmptyLinesAroundBody # rubocop:disable Metrics/ModuleLength
        extend NodePattern::Macros
        include ConfigurableEnforcedStyle
        include RangeHelp

        MSG_EXTRA = 'Extra empty line detected at %<kind>s body %<location>s.'
        MSG_MISSING = 'Empty line missing at %<kind>s body %<location>s.'
        MSG_DEFERRED = 'Empty line missing before first %<type>s definition'

        LEADING_DOT_TYPES = %i[tDOT tANDDOT].to_set.freeze

        def on_new_investigation
          super
          @heredocs_by_line = nil
        end

        private

        # @!method constant_definition?(node)
        def_node_matcher :constant_definition?, '{class module}'

        # @!method access_modifier_send?(node)
        def_node_matcher :access_modifier_send?, '(send nil? {:private :protected :public})'

        # @!method empty_line_required?(node)
        def_node_matcher :empty_line_required?, <<~PATTERN
          {
            any_def class module #access_modifier_send?
            [{(if _ #access_modifier_send? nil?) (if _ nil? #access_modifier_send?)} modifier_form?]
          }
        PATTERN

        def check(node, body, adjusted_first_line: nil)
          return if valid_body_style?(body)
          return if node.single_line?

          first_line = adjusted_first_line || node.first_line
          if (end_line = heredoc_end_line(first_line))
            first_line = end_line
            body = node.children.first if node.kwbegin_type?
          end

          last_line = node.source_range.last_line
          return if first_line >= last_line

          check_body_lines(body, first_line, last_line)
        end

        def check_body_lines(body, first_line, last_line)
          case style
          when :empty_lines_except_namespace
            check_empty_lines_except_namespace(body, first_line, last_line)
          when :empty_lines_special
            check_empty_lines_special(body, first_line, last_line)
          else
            check_both(style, body, first_line, last_line)
          end
        end

        def heredoc_end_line(line)
          return unless processed_source[line - 1].include?('<<')

          heredocs = heredocs_by_line[line]
          heredocs&.map { |str| str.loc.heredoc_end.line }&.max
        end

        def heredocs_by_line
          @heredocs_by_line ||= processed_source.ast.each_node(:any_str)
                                                .select(&:heredoc?).group_by(&:first_line)
        end

        def check_empty_lines_except_namespace(body, first_line, last_line)
          if namespace?(body, with_one_child: true)
            check_both(:no_empty_lines, body, first_line, last_line)
          else
            check_both(:empty_lines, body, first_line, last_line)
          end
        end

        def check_empty_lines_special(body, first_line, last_line)
          return unless body

          if namespace?(body, with_one_child: true)
            check_both(:no_empty_lines, body, first_line, last_line)
          else
            if first_child_requires_empty_line?(body)
              check_beginning(:empty_lines, body, first_line)
            else
              check_no_empty_line_at_beginning(body, first_line)
              check_deferred_empty_line(body)
            end
            check_ending(:empty_lines, body, last_line)
          end
        end

        def check_both(style, body, first_line, last_line)
          case style
          when :beginning_only
            check_beginning(:empty_lines, body, first_line)
            check_ending(:no_empty_lines, body, last_line)
          when :ending_only
            check_beginning(:no_empty_lines, body, first_line)
            check_ending(:empty_lines, body, last_line)
          else
            check_beginning(style, body, first_line)
            check_ending(style, body, last_line)
          end
        end

        def check_beginning(style, body, first_line)
          if body
            return if body.first_line < first_line
            return if body.last_line <= first_line
            return if style == :empty_lines && body.first_line == first_line
            return if nested_definition_on_opening_line?(body, first_line)
          end

          check_source(style, first_line, 'beginning')
        end

        def nested_definition_on_opening_line?(body, first_line)
          first = body.begin_type? ? body.children.first : body
          constant_definition?(first) && first.first_line == first_line && first.multiline?
        end

        def check_ending(style, body, last_line)
          return if style == :empty_lines && body&.last_line == last_line

          check_source(style, last_line - 2, 'end')
        end

        def check_source(style, line_no, desc)
          case style
          when :no_empty_lines
            check_line(style, line_no, message(MSG_EXTRA, desc), &:empty?)
          when :empty_lines
            check_line(style, line_no, message(MSG_MISSING, desc)) { |line| !line.empty? }
          end
        end

        def check_line(style, line, msg)
          return unless yield(processed_source.lines[line])

          offset = style == :empty_lines && msg.include?('end.') ? 2 : 1
          return if style == :empty_lines && leading_dot_line?(line + offset)

          range = source_range(processed_source.buffer, line + offset, 0)
          add_offense(range, message: msg) do |corrector|
            EmptyLineCorrector.correct(corrector, [style, range])
          end
        end

        def leading_dot_line?(line)
          first_token = processed_source.sorted_tokens.find { |token| token.line == line }

          LEADING_DOT_TYPES.include?(first_token&.type)
        end

        def check_no_empty_line_at_beginning(body, first_line)
          return if deferred_empty_line_at_beginning?(body, first_line)

          check_beginning(:no_empty_lines, body, first_line)
        end

        def deferred_empty_line_at_beginning?(body, first_line)
          node = first_empty_line_required_child(body)
          return false unless node
          return false if node.first_line <= first_line

          previous_line_ignoring_comments(node.first_line) <= first_line
        end

        def check_deferred_empty_line(body)
          node = first_empty_line_required_child(body)
          return unless node
          return if same_line_as_previous_statement?(node)

          line = previous_line_ignoring_comments(node.first_line)
          return if processed_source[line].empty?

          range = source_range(processed_source.buffer, line + 2, 0)

          add_offense(range, message: deferred_message(node)) do |corrector|
            EmptyLineCorrector.correct(corrector, [:empty_lines, range])
          end
        end

        def namespace?(body, with_one_child: false)
          if body.begin_type?
            return false if with_one_child

            body.children.all? { |child| constant_definition?(child) }
          else
            constant_definition?(body)
          end
        end

        def first_child_requires_empty_line?(body)
          if body.begin_type?
            empty_line_required?(body.children.first)
          else
            empty_line_required?(body)
          end
        end

        def first_empty_line_required_child(body)
          if body.begin_type?
            body.children.find { |child| empty_line_required?(child) }
          elsif empty_line_required?(body)
            body
          end
        end

        def same_line_as_previous_statement?(node)
          node.left_sibling.last_line == node.first_line
        end

        def previous_line_ignoring_comments(send_line)
          (send_line - 2).downto(0) do |line|
            return line unless comment_line?(processed_source[line])
          end
          0
        end

        def message(type, desc)
          format(type, kind: self.class::KIND, location: desc)
        end

        def deferred_message(node)
          format(MSG_DEFERRED, type: node.type)
        end

        def valid_body_style?(body)
          # When style is `empty_lines`, if the body is empty, we don't enforce
          # the presence OR absence of an empty line
          # But if style is `no_empty_lines`, there must not be an empty line
          body.nil? && style != :no_empty_lines
        end
      end
    end
  end
end
