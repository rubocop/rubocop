# frozen_string_literal: true

module RuboCop
  module Cop
    module Style
      # Identifies instances of sorting and then
      # taking only the first or last element. The same behavior can
      # be accomplished without a relatively expensive sort by using
      # `Enumerable#min` instead of sorting and taking the first
      # element and `Enumerable#max` instead of sorting and taking the
      # last element. Similarly, `Enumerable#min_by` and
      # `Enumerable#max_by` can replace `Enumerable#sort_by` calls
      # after which only the first or last element is used.
      #
      # @safety
      #   This cop is unsafe, because `sort...last` and `max` may not return the
      #   same element in all cases.
      #
      #   In an enumerable where there are multiple elements where ``a <=> b == 0``,
      #   or where the transformation done by the `sort_by` block has the
      #   same result, `sort.last` and `max` (or `sort_by.last` and `max_by`)
      #   will return different elements. `sort.last` will return the last
      #   element but `max` will return the first element.
      #
      #   For example:
      #
      #   [source,ruby]
      #   ----
      #   class MyString < String; end
      #   strings = [MyString.new('test'), 'test']
      #   strings.sort.last.class #=> String
      #   strings.max.class       #=> MyString
      #   ----
      #
      #   [source,ruby]
      #   ----
      #   words = %w(dog horse mouse)
      #   words.sort_by { |word| word.length }.last #=> 'mouse'
      #   words.max_by { |word| word.length }       #=> 'horse'
      #   ----
      #
      # @example
      #   # bad
      #   [2, 1, 3].sort.first
      #   [2, 1, 3].sort[0]
      #   [2, 1, 3].sort.at(0)
      #   [2, 1, 3].sort.slice(0)
      #
      #   # good
      #   [2, 1, 3].min
      #
      #   # bad
      #   [2, 1, 3].sort.last
      #   [2, 1, 3].sort[-1]
      #   [2, 1, 3].sort.at(-1)
      #   [2, 1, 3].sort.slice(-1)
      #
      #   # good
      #   [2, 1, 3].max
      #
      #   # bad
      #   arr.sort_by(&:foo).first
      #   arr.sort_by(&:foo)[0]
      #   arr.sort_by(&:foo).at(0)
      #   arr.sort_by(&:foo).slice(0)
      #
      #   # good
      #   arr.min_by(&:foo)
      #
      #   # bad
      #   arr.sort_by(&:foo).last
      #   arr.sort_by(&:foo)[-1]
      #   arr.sort_by(&:foo).at(-1)
      #   arr.sort_by(&:foo).slice(-1)
      #
      #   # good
      #   arr.max_by(&:foo)
      #
      class RedundantSort < Base
        include RangeHelp
        extend AutoCorrector

        MSG = 'Use `%<suggestion>s` instead of `%<sorter>s...%<accessor_source>s`.'

        RESTRICT_ON_SEND = %i[sort sort_by].freeze

        # @!method redundant_sort?(node)
        def_node_matcher :redundant_sort?, <<~MATCHER
          {
            (call $(call _ $:sort) ${:last :first})
            (call $(call _ $:sort) ${:[] :at :slice} {(int 0) (int -1)})

            (call $(call _ $:sort_by _) ${:last :first})
            (call $(call _ $:sort_by _) ${:[] :at :slice} {(int 0) (int -1)})

            (call (any_block $(call _ ${:sort_by :sort}) ...) ${:last :first})
            (call
              (any_block $(call _ ${:sort_by :sort}) ...)
              ${:[] :at :slice} {(int 0) (int -1)}
            )
          }
        MATCHER

        def self.autocorrect_incompatible_with
          [
            Layout::DotPosition,
            Style::TrailingCommaInArguments,
            Style::TrailingCommaInArrayLiteral,
            Style::TrailingCommaInHashLiteral
          ]
        end

        def on_send(node)
          ancestor, sort_node, sorter, accessor =
            find_redundant_sort(node.parent, node.parent&.parent)
          return unless ancestor

          register_offense(ancestor, sort_node, sorter, accessor)
        end
        alias on_csend on_send

        private

        def find_redundant_sort(*nodes)
          nodes.each do |node|
            if (sort_node, sorter, accessor = redundant_sort?(node))
              return [node, sort_node, sorter, accessor]
            end
          end

          nil
        end

        def register_offense(node, sort_node, sorter, accessor)
          return if code_after_accessor_kept_apart?(node)
          return if comment_or_heredoc_body_in_accessor?(node)

          message = message(node, sorter, accessor)
          add_offense(offense_range(sort_node, node), message: message) do |corrector|
            autocorrect(corrector, node, sort_node, sorter, accessor)
          end
        end

        def code_after_accessor_kept_apart?(node)
          return false unless unremovable_line_break_before_accessor?(node)
          return false if with_logical_operator?(node)

          rest = code_after_accessor(node)

          !rest.empty? && !rest.match?(/\A(#|&?\.|[)\]}])/)
        end

        def unremovable_line_break_before_accessor?(node)
          source = before_accessor_source(node)

          source.include?("\n") && !source.strip.empty?
        end

        def code_after_accessor(node)
          processed_source.lines[node.last_line - 1][node.source_range.last_column..].strip
        end

        def comment_or_heredoc_body_in_accessor?(node)
          range = accessor_range(node)
          comment_in?(range) || heredoc_body_in?(range)
        end

        def comment_in?(range)
          processed_source.comments.any? { |comment| range.contains?(comment.source_range) }
        end

        def heredoc_body_in?(range)
          processed_source.ast.each_node(:any_str).any? do |str_node|
            str_node.heredoc? && range.contains?(str_node.loc.heredoc_body)
          end
        end

        def accessor_range(node)
          node.loc.selector.join(node.source_range.end)
        end

        def offense_range(sort_node, node)
          range_between(sort_node.loc.selector.begin_pos, node.source_range.end_pos)
        end

        def message(node, sorter, accessor)
          accessor_source = range_between(
            node.loc.selector.begin_pos,
            node.source_range.end_pos
          ).source

          format(MSG,
                 suggestion: suggestion(sorter, accessor, arg_value(node)),
                 sorter: sorter,
                 accessor_source: accessor_source)
        end

        def autocorrect(corrector, node, sort_node, sorter, accessor)
          # Replace "sort" or "sort_by" with the appropriate min/max method.
          corrector.replace(sort_node.loc.selector, suggestion(sorter, accessor, arg_value(node)))
          remove_accessor(corrector, node)
        end

        def remove_accessor(corrector, node)
          if removable_line_break_before_accessor?(node)
            corrector.remove(node.receiver.source_range.end.join(node.source_range.end))
          else
            remove_dot_and_accessor(corrector, node)

            if unremovable_line_break_before_accessor?(node) && with_logical_operator?(node)
              replace_with_logical_operator(corrector, node)
            end
          end
        end

        def remove_dot_and_accessor(corrector, node)
          corrector.remove(node.loc.dot) if node.loc.dot
          corrector.remove(accessor_range(node))
        end

        def removable_line_break_before_accessor?(node)
          source = before_accessor_source(node)

          source.include?("\n") && source.strip.empty?
        end

        def before_accessor_source(node)
          selector = node.loc.selector
          dot = node.loc.dot || selector.begin
          gap_before_dot = node.receiver.source_range.end.join(dot.begin)

          gap_before_dot.source + dot.end.join(selector.begin).source
        end

        def replace_with_logical_operator(corrector, node)
          corrector.insert_after(node.child_nodes.first, " #{node.parent.loc.operator.source}")
          corrector.remove(node.parent.loc.operator)
        end

        def suggestion(sorter, accessor, arg)
          base(accessor, arg) + suffix(sorter)
        end

        def base(accessor, arg)
          if accessor == :first || arg&.zero?
            'min'
          elsif accessor == :last || arg == -1
            'max'
          end
        end

        def suffix(sorter)
          case sorter
          when :sort
            ''
          when :sort_by
            '_by'
          end
        end

        def arg_node(node)
          node.first_argument
        end

        def arg_value(node)
          arg_node(node)&.node_parts&.first
        end

        def with_logical_operator?(node)
          return false unless (parent = node.parent)

          parent.operator_keyword? && parent.lhs == node
        end
      end
    end
  end
end
