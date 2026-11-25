# frozen_string_literal: true

module RuboCop
  module Cop
    module Style
      # Enforces consistent style for empty class definitions.
      #
      # This cop can enforce either a standard class definition or `Class.new`
      # for classes with no body.
      #
      # The supported styles are:
      #
      # * class_keyword (default) - prefer standard class definition over `Class.new`
      # * class_new - prefer `Class.new` over class definition
      #
      # One difference between the two styles is that the `Class.new` form does not make
      # the subclass name available to the base class's `inherited` callback.
      # For this reason, `EnforcedStyle: class_keyword` is set as the default style.
      # Class definitions without a superclass, which are not involved in inheritance,
      # are not detected. This ensures safe detection regardless of the applied style.
      # This avoids overlapping responsibilities with the `Lint/EmptyClass` cop.
      #
      # A class definition returns the value of its body, whereas `Class.new` returns the
      # class itself. The cop does not report definitions whose value is used, for example
      # when assigned to a variable or passed as an argument. A definition returned from a
      # block is reported but not autocorrected unless the block result is known to be
      # discarded.
      #
      # Use `AllowedParentClasses` to permit both styles for specific parent classes.
      # For example, adding `StandardError` allows both `Error = Class.new(StandardError)`
      # and `class Error < StandardError; end` regardless of the enforced style.
      #
      # @example EnforcedStyle: class_keyword (default)
      #   # bad
      #   FooError = Class.new(StandardError)
      #
      #   # okish
      #   class FooError < StandardError; end
      #
      #   # good
      #   class FooError < StandardError
      #   end
      #
      # @example EnforcedStyle: class_new
      #   # bad
      #   class FooError < StandardError
      #   end
      #
      #   # bad
      #   class FooError < StandardError; end
      #
      #   # good
      #   FooError = Class.new(StandardError)
      #
      # @example AllowedParentClasses: ['StandardError']
      #   # good - allowed regardless of EnforcedStyle
      #   FooError = Class.new(StandardError)
      #
      #   # good - allowed regardless of EnforcedStyle
      #   class FooError < StandardError
      #   end
      #
      class EmptyClassDefinition < Base
        include ConfigurableEnforcedStyle
        extend AutoCorrector

        MSG_CLASS_KEYWORD =
          'Use the `class` keyword instead of `Class.new` to define an empty class.'
        MSG_CLASS_NEW = 'Use `Class.new` instead of the `class` keyword to define an empty class.'
        STATEMENTS_TYPES = %i[
          begin kwbegin if case case_match while until for any_def class module sclass
        ].freeze

        # @!method class_new_assignment(node)
        def_node_matcher :class_new_assignment, <<~PATTERN
          (casgn _ _ $(send (const {nil? cbase} :Class) :new _))
        PATTERN

        def on_casgn(node)
          return unless %i[class_keyword class_definition].include?(style)
          return unless (class_new_node = class_new_assignment(node))
          return unless class_new_node.first_argument.const_type?

          check_definition(node, class_new_node.first_argument, MSG_CLASS_KEYWORD) do |corrector|
            autocorrect_class_new(corrector, node, class_new_node)
          end
        end

        def on_class(node)
          return unless style == :class_new
          return unless node.parent_class
          return if (body = node.body) && !body.children.empty?
          return if do_end_block_with_command_call?(node.parent_class)

          check_definition(node, node.parent_class, MSG_CLASS_NEW) do |corrector|
            autocorrect_class_definition(corrector, node)
          end
        end

        private

        def check_definition(node, superclass, message)
          return if allowed_parent_classes.include?(superclass.source)

          usage = value_usage(node)
          return if usage == :used

          add_offense(node, message: message) do |corrector|
            yield corrector if usage == :discarded
          end
        end

        def value_usage(node)
          parent = node.parent
          return :discarded if !parent || discarded_in_parent?(parent, node)

          if parent.type?(:any_block, :for) && parent.body.equal?(node)
            return parent.class_constructor? ? :discarded : :block_result
          end

          forwards_value?(parent, node) ? value_usage(parent) : :used
        end

        def discarded_in_parent?(parent, node)
          return true if parent.type?(:begin, :kwbegin) && !parent.children.last.equal?(node)

          parent.type?(:while, :until, :while_post, :until_post) && parent.body.equal?(node)
        end

        def forwards_value?(parent, node)
          case parent.type
          when :begin, :kwbegin, :rescue, :ensure then true
          when :class, :module, :sclass, :when, :in_pattern, :resbody then parent.body.equal?(node)
          when :if, :case, :case_match then !parent.condition.equal?(node)
          when :and, :or then parent.rhs.equal?(node)
          else false
          end
        end

        def allowed_parent_classes
          cop_config.fetch('AllowedParentClasses', [])
        end

        def do_end_block_with_command_call?(node)
          return false if node.type?(*STATEMENTS_TYPES)
          return do_end_block_on_command_call?(node) if node.any_block_type?

          node.each_child_node.any? { |child| do_end_block_with_command_call?(child) }
        end

        def do_end_block_on_command_call?(block)
          send_node = block.send_node
          return true if block.keywords? && send_node.arguments? && !send_node.parenthesized?

          do_end_block_with_command_call?(send_node)
        end

        def autocorrect_class_new(corrector, node, class_new_node)
          indent = ' ' * node.loc.column
          class_name = constant_name(node)
          parent_class_name = class_new_node.first_argument.source

          corrector.replace(node, "class #{class_name} < #{parent_class_name}\n#{indent}end")
        end

        # Preserve any namespace on the assigned constant (e.g. `Foo::Bar` or `::Bar`),
        # which `node.name` drops.
        def constant_name(node)
          node.loc.name.with(begin_pos: node.source_range.begin_pos).source
        end

        def autocorrect_class_definition(corrector, node)
          class_name = node.identifier.source
          parent_class_name = node.parent_class.source

          corrector.replace(node, "#{class_name} = Class.new(#{parent_class_name})")
        end
      end
    end
  end
end
