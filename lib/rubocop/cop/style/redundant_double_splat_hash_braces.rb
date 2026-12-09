# frozen_string_literal: true

module RuboCop
  module Cop
    module Style
      # Checks for redundant uses of double splat hash braces.
      #
      # @example
      #
      #   # bad
      #   do_something(**{foo: bar, baz: qux})
      #
      #   # good
      #   do_something(foo: bar, baz: qux)
      #
      #   # bad
      #   do_something(**{foo: bar, baz: qux}.merge(options))
      #
      #   # good
      #   do_something(foo: bar, baz: qux, **options)
      #
      class RedundantDoubleSplatHashBraces < Base
        extend AutoCorrector

        MSG = 'Remove the redundant double splat and braces, use keyword arguments directly.'
        MERGE_METHODS = %i[merge merge!].freeze

        # `Style/TrailingCommaInHashLiteral` adds a comma to the hash literal whose braces
        # this cop removes in the same pass, which would leave a dangling comma.
        def self.autocorrect_incompatible_with
          [Style::TrailingCommaInHashLiteral]
        end

        # rubocop:disable-next Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity
        def on_hash(node)
          return if node.pairs.empty? || node.pairs.any?(&:hash_rocket?)
          return unless (parent = node.parent)
          return unless parent.type?(:call, :kwsplat)
          return unless mergeable?(parent)
          return unless (kwsplat = node.each_ancestor(:kwsplat).first)
          return if !node.braces? || allowed_double_splat_receiver?(kwsplat)

          add_offense(kwsplat) do |corrector|
            autocorrect(corrector, node, kwsplat)
          end
        end

        private

        def allowed_double_splat_receiver?(kwsplat)
          first_child = kwsplat.children.first
          return true if first_child.any_block_type?
          return false unless first_child.call_type?

          root_receiver = root_receiver(first_child)

          !root_receiver&.hash_type?
        end

        def autocorrect(corrector, node, kwsplat)
          return if contains_comment_or_heredoc_end?(kwsplat)

          corrector.remove(kwsplat.loc.operator)
          corrector.remove(opening_brace(node))
          corrector.remove(closing_brace(node))

          merge_methods = select_merge_method_nodes(kwsplat)
          return if merge_methods.empty?

          autocorrect_merge_methods(corrector, merge_methods, kwsplat)
        end

        # A string end at column zero may close a heredoc opened by an earlier argument.
        def contains_comment_or_heredoc_end?(kwsplat)
          return false if kwsplat.single_line?

          processed_source.tokens_within(kwsplat).any? do |token|
            token.comment? || (token.type == :tSTRING_END && token.column.zero?)
          end
        end

        def root_receiver(node)
          receiver = node.receiver
          if receiver&.receiver
            root_receiver(receiver)
          else
            receiver
          end
        end

        def select_merge_method_nodes(kwsplat)
          kwsplat.each_descendant(:call).select do |node|
            mergeable?(node)
          end
        end

        def opening_brace(node)
          node.loc.begin.join(node.children.first.source_range.begin)
        end

        def closing_brace(node)
          node.children.last.source_range.end.join(node.loc.end)
        end

        def autocorrect_merge_methods(corrector, merge_methods, kwsplat)
          range = range_of_merge_methods(merge_methods)

          new_kwsplat_arguments = kwsplat.each_descendant(:call).map do |descendant|
            convert_to_new_arguments(descendant)
          end
          new_source = new_kwsplat_arguments.compact.reverse.unshift('').join(', ')

          corrector.replace(range, new_source)
        end

        def range_of_merge_methods(merge_methods)
          begin_merge_method = merge_methods.last
          end_merge_method = merge_methods.first

          begin_merge_method.loc.dot.begin.join(end_merge_method.source_range.end)
        end

        def convert_to_new_arguments(node)
          return unless mergeable?(node)

          node.arguments.map do |arg|
            if arg.hash_type?
              hash_argument_source(arg)
            else
              "**#{arg.source}"
            end
          end
        end

        def mergeable?(node)
          return true unless node.call_type?
          return false unless MERGE_METHODS.include?(node.method_name)
          return true unless (parent = node.parent)

          mergeable?(parent)
        end

        # A braced hash literal passed to `merge` must have its braces stripped so
        # its pairs join the surrounding keyword arguments. Keeping the braces would
        # produce a positional hash after keyword arguments, which is invalid Ruby.
        def hash_argument_source(hash)
          return hash.source unless hash.braces?

          hash.pairs.map(&:source).join(', ')
        end
      end
    end
  end
end
