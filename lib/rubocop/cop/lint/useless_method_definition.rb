# frozen_string_literal: true

module RuboCop
  module Cop
    module Lint
      # Checks for useless method definitions, specifically: empty constructors
      # and methods just delegating to `super`.
      #
      # Methods that change the visibility of the inherited method, such as a `super`-only
      # method defined under `private` or `protected`, are not considered useless.
      #
      # @safety
      #   This cop is unsafe as it can register false positives for cases when an empty
      #   constructor just overrides the parent constructor, which is bad anyway.
      #
      # @example
      #   # bad
      #   def initialize
      #     super
      #   end
      #
      #   def method
      #     super
      #   end
      #
      #   # good - with default arguments
      #   def initialize(x = Object.new)
      #     super
      #   end
      #
      #   # good
      #   def initialize
      #     super
      #     initialize_internals
      #   end
      #
      #   def method(*args)
      #     super(:extra_arg, *args)
      #   end
      #
      #   # good - changes the visibility of the inherited method
      #   private
      #
      #   def method
      #     super
      #   end
      #
      class UselessMethodDefinition < Base
        include VisibilityHelp
        extend AutoCorrector

        MSG = 'Useless method definition detected.'

        ALWAYS_PRIVATE_METHODS = %i[
          initialize initialize_copy initialize_clone initialize_dup respond_to_missing?
        ].to_set.freeze

        def on_def(node)
          return if use_rest_or_optional_args?(node)
          return unless delegating?(node.body, node)
          return if changes_visibility?(node)

          statement = visibility_declaration(node) || node
          return unless removable_statement?(statement)

          add_offense(node) { |corrector| corrector.remove(statement) }
        end
        alias on_defs on_def

        private

        def visibility_declaration(node)
          parent = node.parent
          parent if parent&.send_type? && parent.non_bare_access_modifier? && parent.arguments.one?
        end

        def removable_statement?(node)
          parent = node.parent
          return true unless parent

          return true if parent.any_block_type? && parent.body.equal?(node)

          if parent.type?(:begin, :kwbegin)
            return true unless parent.children.last.equal?(node)
          elsif !statement_body?(parent, node)
            return false
          end

          removable_statement?(parent)
        end

        def statement_body?(parent, node)
          if parent.if_type?
            !parent.ternary? && !parent.modifier_form? && !parent.condition.equal?(node)
          else
            parent.type?(:class, :module, :sclass) && parent.body.equal?(node)
          end
        end

        def changes_visibility?(node)
          return false if node.defs_type? || ALWAYS_PRIVATE_METHODS.include?(node.method_name)
          return !node.parent.method?(:public) if node.parent&.send_type?
          return false if node_visibility_from_visibility_inline_on_method_name(node)

          node_visibility(node) != :public
        end

        def use_rest_or_optional_args?(node)
          node.arguments.any? { |arg| arg.type?(:restarg, :optarg, :kwoptarg, :kwrestarg) }
        end

        def delegating?(node, def_node)
          if node&.zsuper_type?
            true
          elsif node&.super_type?
            node.arguments.map(&:source) == def_node.arguments.map(&:source)
          else
            false
          end
        end
      end
    end
  end
end
