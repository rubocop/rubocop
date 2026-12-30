# frozen_string_literal: true

module RuboCop
  module Cop
    module Lint
      # Looks for expressions containing multiple binary operators
      # where precedence is ambiguous due to lack of parentheses. For example,
      # in `1 + 2 * 3`, the multiplication will happen before the addition, but
      # lexically it appears that the addition will happen first.
      #
      # The cop does not consider unary operators (ie. `!a` or `-b`) or comparison
      # operators (ie. `a =~ b`) because those are not ambiguous.
      #
      # NOTE: Ranges are handled by `Lint/AmbiguousRange`.
      #
      # The precedence of the arithmetic operators (`+`, `-`, `*`, `/`, `%` and
      # `**`) matches what everybody learned in school, so with
      # `AllowArithmeticPrecedence: true` the cop accepts expressions that mix
      # only those. Mixing them with any other operator is still an offense,
      # and so is an expression with a string or array literal as an operand
      # (`'%d items' % a + b`), since that isn't arithmetic.
      #
      # @example
      #   # bad
      #   a || b && c
      #   a << b + c
      #
      #   # good (different precedence)
      #   a || (b && c)
      #   a << (b + c)
      #
      #   # good (same precedence)
      #   a + b + c
      #   a * b / c % d
      #
      # @example AllowArithmeticPrecedence: false (default)
      #   # bad
      #   a + b * c
      #   2 * n + 1
      #   a ** b - c
      #
      #   # good
      #   a + (b * c)
      #   (2 * n) + 1
      #   (a ** b) - c
      #
      # @example AllowArithmeticPrecedence: true
      #   # bad
      #   a & b * c
      #   a + b || c
      #   '%d items' % a + b
      #
      #   # good
      #   a & (b * c)
      #   (a + b) || c
      #   ('%d items' % a) + b
      #
      #   # good
      #   a + b * c
      #   2 * n + 1
      #   a ** b - c
      class AmbiguousOperatorPrecedence < Base
        extend AutoCorrector

        # See https://ruby-doc.org/core-3.0.2/doc/syntax/precedence_rdoc.html
        ARITHMETIC_PRECEDENCE = [%i[**], %i[* / %], %i[+ -]].freeze
        PRECEDENCE = [*ARITHMETIC_PRECEDENCE, %i[<< >>], %i[&], %i[| ^], %i[&&], %i[||]].freeze
        RESTRICT_ON_SEND = PRECEDENCE.flatten.freeze
        ARITHMETIC_OPERATORS = ARITHMETIC_PRECEDENCE.flatten.to_set.freeze
        MSG = 'Wrap expressions with varying precedence with parentheses to avoid ambiguity.'

        def self.autocorrect_incompatible_with
          [Style::LineEndConcatenation]
        end

        def on_and(node)
          return unless (parent = node.parent)

          return if parent.begin_type? # if the `and` is in a `begin`, it's parenthesized already
          return unless parent.or_type?

          add_offense(node) do |corrector|
            autocorrect(corrector, node)
          end
        end

        def on_send(node)
          # `foo.*` is a regular method call, not a binary operator.
          return if node.parenthesized? || node.loc.dot

          return unless (parent = node.parent)
          return unless operator?(parent)
          return unless greater_precedence?(node, parent)
          return if allowed_arithmetic?(node, parent)

          add_offense(node) do |corrector|
            autocorrect(corrector, node)
          end
        end

        private

        def precedence(node)
          PRECEDENCE.index { |operators| operators.include?(operator_name(node)) }
        end

        def operator?(node)
          return node.operator_keyword? unless node.send_type?

          !node.loc.dot && RESTRICT_ON_SEND.include?(node.method_name)
        end

        def greater_precedence?(node1, node2)
          node1_precedence = precedence(node1)
          node2_precedence = precedence(node2)
          return false unless node1_precedence && node2_precedence

          node2_precedence > node1_precedence
        end

        def allowed_arithmetic?(node, parent)
          return false unless cop_config['AllowArithmeticPrecedence']

          arithmetic?(node) && arithmetic?(parent)
        end

        def arithmetic?(node)
          node.send_type? && ARITHMETIC_OPERATORS.include?(node.method_name) &&
            [node.receiver, node.first_argument].none? { |operand| string_or_array?(operand) }
        end

        # `%`, `+` and `*` on a string or an array are formatting, concatenation
        # and repetition, where the school rules are of no help.
        def string_or_array?(node)
          node.type?(:str, :dstr, :array)
        end

        def operator_name(node)
          if node.send_type?
            node.method_name
          else
            node.operator.to_sym
          end
        end

        def autocorrect(corrector, node)
          corrector.wrap(node, '(', ')')
        end
      end
    end
  end
end
