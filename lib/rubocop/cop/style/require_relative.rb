# frozen_string_literal: true

module RuboCop
  module Cop
    module Style
      # Checks for `require` with a path built from the directory of the current
      # file, and suggests `require_relative` instead.
      #
      # `require_relative` resolves the path from the current file directly,
      # so there is no need to build an absolute path with `__dir__` or
      # `File.dirname(__FILE__)` first.
      #
      # Paths built with `File.expand_path('../foo', __FILE__)` are left to
      # `Style/ExpandPathArguments`, which turns them into
      # `File.expand_path('foo', __dir__)` first.
      #
      # @safety
      #   Autocorrection is unsafe because `File.dirname(__FILE__)` is not
      #   resolved through symbolic links and can be relative to the working
      #   directory, while `require_relative` always starts from the real path
      #   of the current file. In those cases the corrected code can load a
      #   different file.
      #
      # @example
      #   # bad
      #   require File.expand_path('foo', __dir__)
      #   require File.join(__dir__, 'foo')
      #   require "#{__dir__}/foo"
      #   require __dir__ + '/foo'
      #   require File.join(File.dirname(__FILE__), 'foo')
      #
      #   # good
      #   require_relative 'foo'
      #
      class RequireRelative < Base
        include RangeHelp
        extend AutoCorrector

        MSG = 'Use `require_relative` to require a file relative to the current file.'
        RESTRICT_ON_SEND = %i[require].freeze

        # @!method require_argument(node)
        def_node_matcher :require_argument, <<~PATTERN
          (send nil? :require $_)
        PATTERN

        # @!method current_dir?(node)
        def_node_matcher :current_dir?, <<~PATTERN
          {
            (send nil? :__dir__)
            (send (const {nil? cbase} :File) :dirname #file_keyword?)
          }
        PATTERN

        # @!method expand_path_from_current_dir(node)
        def_node_matcher :expand_path_from_current_dir, <<~PATTERN
          (send (const {nil? cbase} :File) :expand_path $str #current_dir?)
        PATTERN

        # @!method join_with_current_dir(node)
        def_node_matcher :join_with_current_dir, <<~PATTERN
          (send (const {nil? cbase} :File) :join #current_dir? $str+)
        PATTERN

        # @!method concat_with_current_dir(node)
        def_node_matcher :concat_with_current_dir, <<~PATTERN
          (send #current_dir? :+ $str)
        PATTERN

        # @!method interpolate_current_dir(node)
        def_node_matcher :interpolate_current_dir, <<~PATTERN
          (dstr (begin #current_dir?) $[str #leading_separator?] ...)
        PATTERN

        def on_send(node)
          return unless (argument = require_argument(node))
          return unless (relative_path = relative_path(argument))

          add_offense(node) do |corrector|
            corrector.replace(node.loc.selector, 'require_relative')
            corrector.replace(argument, relative_path)
          end
        end

        private

        def relative_path(argument)
          if (path = expand_path_from_current_dir(argument))
            expanded_relative_path(path)
          elsif (paths = join_with_current_dir(argument))
            joined_relative_path(paths.map(&:value))
          elsif (path = concat_with_current_dir(argument))
            concatenated_relative_path(path.value)
          elsif (path = interpolate_current_dir(argument))
            interpolated_relative_path(argument, path)
          end
        end

        def expanded_relative_path(path)
          path.source unless path.value.empty? || path.value.start_with?('~')
        end

        def joined_relative_path(values)
          path = File.join(*values).delete_prefix('/')
          to_string_literal(path) unless path.empty?
        end

        def concatenated_relative_path(value)
          return unless value.start_with?('/') && value.length > 1

          to_string_literal(value.delete_prefix('/'))
        end

        def interpolated_relative_path(node, path)
          return unless node.loc?(:begin)

          relative_path = range_between(path.source_range.begin_pos + 1, node.loc.end.begin_pos)
          return if relative_path.empty?

          "#{node.loc.begin.source}#{relative_path.source}#{node.loc.end.source}"
        end

        def file_keyword?(node)
          node.str_type? && node.source == '__FILE__'
        end

        def leading_separator?(node)
          node.source.start_with?('/')
        end
      end
    end
  end
end
