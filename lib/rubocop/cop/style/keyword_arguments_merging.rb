# frozen_string_literal: true

module RuboCop
  module Cop
    module Style
      # When passing an existing hash as keyword arguments, provide additional arguments
      # directly rather than using `merge`.
      #
      # Providing arguments directly is more performant than using `merge`, and
      # also leads to shorter and simpler code.
      #
      # @example
      #   # bad
      #   some_method(**opts.merge(foo: true))
      #   some_method(**opts.merge(other_opts))
      #
      #   # good
      #   some_method(**opts, foo: true)
      #   some_method(**opts, **other_opts)
      #
      class KeywordArgumentsMerging < Base
        extend AutoCorrector

        MSG = 'Provide additional arguments directly rather than using `merge`.'

        # @!method merge_kwargs?(node)
        def_node_matcher :merge_kwargs?, <<~PATTERN
          (send _ _
            ...
            (hash
              (kwsplat
                $(send $!nil? :merge $_+))
              ...))
        PATTERN

        def on_kwsplat(node)
          return unless (ancestor = node.parent&.parent)

          merge_kwargs?(ancestor) do |merge_node, hash_node, other_hash_node|
            next unless merge_node.parent.equal?(node)
            next if other_hash_node.any? { |arg| arg.type?(:block_pass, :splat, :forwarded_args) }

            add_offense(merge_node) do |corrector|
              next if contains_heredoc?(node)

              autocorrect(corrector, node, hash_node, other_hash_node)
            end
          end
        end

        private

        def contains_heredoc?(node)
          node.each_descendant(:any_str).any?(&:heredoc?)
        end

        def autocorrect(corrector, kwsplat_node, hash_node, other_hash_node)
          replacements = other_hash_node.filter_map { |arg| format_argument(arg) }
          replacement = ["**#{hash_node.source}", *replacements].join(', ')

          corrector.replace(kwsplat_node, replacement)
        end

        def format_argument(node)
          return "**#{node.source}" unless node.hash_type?
          return if node.children.empty?

          node.braces? ? node.source[1...-1] : node.source
        end
      end
    end
  end
end
