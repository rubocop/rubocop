# frozen_string_literal: true

module RuboCop
  module Cop
    module Style
      # Checks for the instantiation of an array using a redundant `Array` constructor.
      # Autocorrect replaces it with an array literal which is the simplest and fastest.
      #
      # @example
      #
      #   # bad
      #   Array.new([])
      #   Array[]
      #   Array([])
      #   Array.new(['foo', 'foo', 'foo'])
      #   Array['foo', 'foo', 'foo']
      #   Array(['foo', 'foo', 'foo'])
      #
      #   # good
      #   []
      #   ['foo', 'foo', 'foo']
      #   Array.new(3, 'foo')
      #   Array.new(3) { 'foo' }
      #
      class RedundantArrayConstructor < Base
        extend AutoCorrector

        MSG = 'Remove the redundant `Array` constructor.'

        RESTRICT_ON_SEND = %i[new [] Array].freeze

        def self.autocorrect_incompatible_with
          [Layout::MultilineMethodCallBraceLayout, Style::TrailingCommaInArguments]
        end

        # @!method redundant_array_constructor(node)
        def_node_matcher :redundant_array_constructor, <<~PATTERN
          {
            (send
              (const {nil? cbase} :Array) :new
              $(array ...))
            (send
              (const {nil? cbase} :Array) :[]
              $...)
            (send
              nil? :Array
              $(array ...))
          }
        PATTERN

        def on_send(node)
          return unless (array_literal = redundant_array_constructor(node))

          receiver = node.receiver
          selector = node.loc.selector

          if node.method?(:new)
            range = receiver.source_range.join(selector)
            replacement = array_literal
          elsif node.method?(:Array)
            range = selector
            replacement = array_literal
          else
            range = receiver
            replacement = selector.begin.join(node.source_range.end)
          end

          register_offense(range, node, replacement)
        end

        private

        def register_offense(range, node, replacement)
          replacement = replacement.source_range if replacement.is_a?(AST::Node)

          add_offense(range) do |corrector|
            next if takes_block?(node) || arguments_after_brackets?(node)
            next if removes_comment_or_heredoc?(node, replacement)

            corrector.remove(node.source_range.begin.join(replacement.begin))
            corrector.remove(replacement.end.join(node.source_range.end))
          end
        end

        def takes_block?(node)
          node.block_literal? || node.block_argument?
        end

        # The selector spans `[1]` in `Array[1]`, but only `[]` in `Array.[](1)`.
        def arguments_after_brackets?(node)
          node.method?(:[]) && node.loc.selector.end_pos < node.source_range.end_pos
        end

        def removes_comment_or_heredoc?(node, literal)
          return false if node.single_line?

          processed_source.tokens_within(node).any? do |token|
            (token.comment? || token.type == :tSTRING_END) && !literal.contains?(token.pos)
          end
        end
      end
    end
  end
end
