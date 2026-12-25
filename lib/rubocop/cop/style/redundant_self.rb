# frozen_string_literal: true

module RuboCop
  module Cop
    module Style
      # Checks for redundant uses of `self`.
      #
      # The usage of `self` is only needed when:
      #
      # * Sending a message to same object with zero arguments in
      #   presence of a method name clash with an argument or a local
      #   variable.
      #
      # * Calling an attribute writer to prevent a local variable assignment.
      #
      # Note, with using explicit self you can only send messages with public or
      # protected scope, you cannot send private messages this way.
      #
      # Note we allow uses of `self` with operators because it would be awkward
      # otherwise. In Ruby 3.4 and later, an argumentless `self.it` in a block
      # needs its receiver to distinguish it from the implicit block parameter.
      # On earlier Rubies, the cop allows it in blocks without explicit parameters,
      # following `Lint/ItWithoutArgumentsInBlock`.
      #
      # @example
      #
      #   # bad
      #   def foo(bar)
      #     self.baz
      #   end
      #
      #   # good
      #   def foo(bar)
      #     self.bar  # Resolves name clash with the argument.
      #   end
      #
      #   def foo
      #     bar = 1
      #     self.bar  # Resolves name clash with the local variable.
      #   end
      #
      #   def foo
      #     %w[x y z].select do |bar|
      #       self.bar == bar  # Resolves name clash with argument of the block.
      #     end
      #   end
      class RedundantSelf < Base
        extend AutoCorrector

        MSG = 'Redundant `self` detected.'
        KERNEL_METHODS = Kernel.methods(false)
        KEYWORDS = %i[alias and begin break case class def defined? do
                      else elsif end ensure false for if in module
                      next nil not or redo rescue retry return self
                      super then true undef unless until when while
                      yield __FILE__ __LINE__ __ENCODING__].freeze

        def self.autocorrect_incompatible_with
          [Layout::DotPosition, Lint::RedundantStringCoercion]
        end

        def initialize(config = nil, options = nil)
          super
          @allowed_send_nodes = Set.new.compare_by_identity
        end

        # Assignment of self.x

        def on_or_asgn(node)
          allow_self(node.lhs)
        end
        alias on_and_asgn on_or_asgn

        def on_op_asgn(node)
          allow_self(node.lhs)
        end

        def on_send(node)
          return unless node.self_receiver? && regular_method_call?(node)
          return if multiple_assignment_target?(node)
          return if allowed_send_node?(node)
          return if it_method_in_block?(node)

          add_offense(node.receiver) do |corrector|
            corrector.remove(node.receiver)
            corrector.remove(node.loc.dot)
          end
        end

        private

        def multiple_assignment_target?(node)
          return false unless (parent = node.parent)

          parent = parent.parent if parent.splat_type?

          parent.mlhs_type?
        end

        def allowed_send_node?(node)
          @allowed_send_nodes.include?(node) ||
            processed_source.variable_analysis.variable_visible?(node.method_name, node) ||
            assigned_in_conditional?(node) ||
            KERNEL_METHODS.include?(node.method_name)
        end

        # In `a = self.a if self.a` the variable is declared in front of the
        # condition. The same condition in a regular `if` is accepted as well.
        def assigned_in_conditional?(node)
          node.each_ancestor(:if, :while, :until).any? do |conditional|
            within?(node, conditional.condition) &&
              conditional.each_descendant(:lvasgn).any? { |asgn| asgn.name == node.method_name }
          end
        end

        def within?(node, ancestor)
          node.equal?(ancestor) || node.each_ancestor.any? { |other| other.equal?(ancestor) }
        end

        def it_method_in_block?(node)
          return false unless node.method?(:it) && !node.arguments? && !node.block_literal?
          return in_block_scope?(node) if target_ruby_version >= 3.4

          # Before Ruby 3.4, follow the warning about calls in blocks without explicit parameters.
          return false unless (block = node.each_ancestor(:block).first)

          block.arguments.empty_and_without_delimiters?
        end

        # Parameters and bodies belong to the new scope, but receivers and call arguments do not.
        def in_block_scope?(node)
          while (parent = node.parent)
            if VariableForce::SCOPE_TYPES.include?(parent.type) &&
               (node.args_type? || parent.body.equal?(node))
              return parent.any_block_type?
            end

            node = parent
          end
          false
        end

        def regular_method_call?(node)
          !(node.operator_method? ||
            KEYWORDS.include?(node.method_name) ||
            node.camel_case_method? ||
            node.setter_method? ||
            node.implicit_call?)
        end

        def allow_self(node)
          return unless node.send_type? && node.self_receiver?

          @allowed_send_nodes.add(node)
        end
      end
    end
  end
end
