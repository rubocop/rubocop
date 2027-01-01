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

        def on_kwsplat(node)
          hash, merge_calls = hash_and_merge_calls(node)
          return unless keyword_hash?(hash)

          add_offense(node) do |corrector|
            next if contains_comment_or_heredoc_end?(node)

            corrector.remove(node.loc.operator)
            corrector.remove(opening_brace(hash))
            corrector.remove(closing_brace(hash))
            autocorrect_merge_calls(corrector, merge_calls) unless merge_calls.empty?
          end
        end

        private

        def hash_and_merge_calls(kwsplat)
          receiver = kwsplat.children.first
          calls = []
          while receiver&.call_type? && MERGE_METHODS.include?(receiver.method_name)
            return if receiver.arguments.any? { |arg| arg.type?(:block_pass, :splat) }

            calls << receiver
            receiver = receiver.receiver
          end
          [receiver, calls]
        end

        def keyword_hash?(node)
          node&.hash_type? && node.braces? && !node.pairs.empty? && node.pairs.none?(&:hash_rocket?)
        end

        # A string end at column zero may close a heredoc opened by an earlier argument.
        def contains_comment_or_heredoc_end?(kwsplat)
          return false if kwsplat.single_line?

          processed_source.tokens_within(kwsplat).any? do |token|
            token.comment? || (token.type == :tSTRING_END && token.column.zero?)
          end
        end

        def opening_brace(node)
          node.loc.begin.join(node.children.first.source_range.begin)
        end

        def closing_brace(node)
          node.children.last.source_range.end.join(node.loc.end)
        end

        def autocorrect_merge_calls(corrector, calls)
          range = calls.last.loc.dot.begin.join(calls.first.source_range.end)
          arguments = calls.reverse.flat_map(&:arguments)
          sources = arguments.flat_map { |arg| merge_argument_sources(arg) }
          corrector.replace(range, sources.map { |source| ", #{source}" }.join)
        end

        # A braced hash would be positional after keyword arguments, which is invalid Ruby.
        def merge_argument_sources(arg)
          return "**#{arg.source}" unless arg.hash_type?
          return arg.source unless arg.braces?

          arg.children.map(&:source)
        end
      end
    end
  end
end
