# frozen_string_literal: true

module RuboCop
  module Cop
    module Lint
      # Sort globbed results by default in Ruby 3.0.
      # This cop checks for redundant `sort` method to `Dir.glob` and `Dir[]`.
      #
      # @safety
      #   This cop is unsafe, in case of having a file and a directory with
      #   identical names, since directory will be loaded before the file, which
      #   will break `exe/files.rb` that rely on `exe.rb` file.
      #
      # @example
      #
      #   # bad
      #   Dir.glob('./lib/**/*.rb').sort.each do |file|
      #   end
      #
      #   Dir['./lib/**/*.rb'].sort.each do |file|
      #   end
      #
      #   # good
      #   Dir.glob('./lib/**/*.rb').each do |file|
      #   end
      #
      #   Dir['./lib/**/*.rb'].each do |file|
      #   end
      #
      class RedundantDirGlobSort < Base
        include RangeHelp
        extend AutoCorrector
        extend TargetRubyVersion

        minimum_target_ruby_version 3.0

        MSG = 'Remove redundant `sort`.'
        RESTRICT_ON_SEND = %i[sort].freeze
        GLOB_METHODS = %i[glob []].freeze

        def self.autocorrect_incompatible_with
          [Layout::DotPosition]
        end

        def on_send(node)
          return unless dir_glob?(node.receiver)
          # `sort` with a comparator block or block-pass changes the order, so it is
          # not redundant with the default sorting performed by `Dir.glob`/`Dir[]`.
          return if sort_with_comparator?(node) || multiple_argument?(node.receiver)

          selector = node.loc.selector

          add_offense(selector) do |corrector|
            next if heredoc_before_sort?(node, selector)

            autocorrect(corrector, node.loc.dot, selector)
          end
        end

        private

        def dir_glob?(receiver)
          return false unless receiver&.receiver&.const_type?
          return false unless receiver.receiver.short_name == :Dir

          GLOB_METHODS.include?(receiver.method_name)
        end

        def multiple_argument?(glob_method)
          glob_method.arguments.count >= 2 || glob_method.first_argument&.splat_type?
        end

        def sort_with_comparator?(node)
          node.parent&.any_block_type? || node.last_argument&.block_pass_type?
        end

        def heredoc_before_sort?(node, selector)
          gap = node.receiver.source_range.end.join(selector.begin)
          return false if gap.single_line?

          processed_source.tokens_within(gap).any? { |token| token.type == :tSTRING_END }
        end

        def autocorrect(corrector, dot, selector)
          range = dot.join(selector)

          if processed_source.contains_comment?(range)
            corrector.remove(dot)
            corrector.remove(selector)
          else
            corrector.remove(removal_range(range))
          end
        end

        def removal_range(range)
          range_with_space = range_with_surrounding_space(range, side: :left)
          return range if comment_line_joined_with_code?(range_with_space, range)

          range_with_space
        end

        def comment_line_joined_with_code?(range_with_space, range)
          comment = processed_source.comment_at_line(range_with_space.line)
          return false if comment&.source_range&.end_pos != range_with_space.begin_pos

          !processed_source.lines[range.last_line - 1][range.last_column..].strip.empty?
        end
      end
    end
  end
end
