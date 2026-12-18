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
            calls << receiver
            receiver = receiver.receiver
          end
          [receiver, calls]
        end

        def keyword_hash?(node)
          node&.hash_type? && node.braces? && !node.pairs.empty? && node.pairs.none?(&:hash_rocket?)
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
          corrector.replace(range, arguments.map { |arg| ", #{merge_argument_source(arg)}" }.join)
        end

        def merge_argument_source(arg)
          arg.hash_type? ? hash_argument_source(arg) : "**#{arg.source}"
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
