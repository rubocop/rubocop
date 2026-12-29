# frozen_string_literal: true

module RuboCop
  module Cop
    module Lint
      # Checks for ambiguous regexp literals in the first argument of
      # a method invocation without parentheses.
      #
      # @example
      #
      #   # bad
      #
      #   # This is interpreted as a method invocation with a regexp literal,
      #   # but it could possibly be `/` method invocations.
      #   # (i.e. `do_something./(pattern)./(i)`)
      #   do_something /pattern/i
      #
      #   # good
      #
      #   # With parentheses, there's no ambiguity.
      #   do_something(/pattern/i)
      class AmbiguousRegexpLiteral < Base
        extend AutoCorrector

        MSG = 'Ambiguous regexp literal. Parenthesize the method arguments ' \
              "if it's surely a regexp literal, or add a whitespace to the " \
              'right of the `/` if it should be a division.'

        def on_new_investigation
          processed_source.diagnostics.each do |diagnostic|
            if target_ruby_version >= 3.0
              next unless diagnostic.reason == :ambiguous_regexp
            else
              next unless diagnostic.reason == :ambiguous_literal
            end

            offense_node = find_offense_node_by(diagnostic)

            add_offense(diagnostic.location, severity: diagnostic.level) do |corrector|
              autocorrect(corrector, offense_node)
            end
          end
        end

        private

        def autocorrect(corrector, node)
          if operand_of_not?(node)
            corrector.wrap(node, '(', ')')
          else
            add_parentheses(node, corrector)
          end
        end

        def find_offense_node_by(diagnostic)
          node = processed_source.ast.each_node(:regexp).find do |regexp_node|
            regexp_node.source_range.begin_pos == diagnostic.location.begin_pos
          end
          find_keyword_node(node) || find_offense_node(node.parent, node)
        end

        # Finds the `defined?`, `super` or `yield` whose operand or arguments start with the regexp.
        def find_keyword_node(regexp_node)
          regexp_node.each_ancestor(:defined?, :super, :yield).find do |node|
            node.first_argument.source_range.begin_pos == regexp_node.source_range.begin_pos
          end
        end

        def find_offense_node(node, regexp_receiver)
          return node if offense_node?(node)

          if (node.parent.call_type? && node.receiver) ||
             method_chain_to_regexp_receiver?(node, regexp_receiver) ||
             part_of_hash_argument?(node)
            node = find_offense_node(node.parent, regexp_receiver)
          end

          node
        end

        def offense_node?(node)
          first_argument_is_regexp?(node) || !node.parent || operand_of_not?(node)
        end

        def first_argument_is_regexp?(node)
          node.call_type? && node.first_argument&.regexp_type?
        end

        def operand_of_not?(node)
          parent = node.parent

          parent&.send_type? && parent.prefix_not?
        end

        def method_chain_to_regexp_receiver?(node, regexp_receiver)
          return false unless (parent = node.parent)
          return false unless (parent_receiver = parent.receiver)

          parent.parent && parent_receiver.receiver == regexp_receiver
        end

        def part_of_hash_argument?(node)
          node.pair_type? || node.parent.pair_type? || (node.hash_type? && !node.braces?)
        end
      end
    end
  end
end
