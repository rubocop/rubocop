# frozen_string_literal: true

module RuboCop
  module Cop
    module Style
      # Checks for single-line method definitions that contain a body.
      # Single-line methods with a body are harder to read and debug
      # than their multi-line equivalents. It will accept single-line
      # methods with no body.
      #
      # Endless methods added in Ruby 3.0 are also accepted by this cop.
      #
      # If `Style/EndlessMethod` is enabled with `EnforcedStyle: allow_single_line`, `allow_always`,
      # `require_single_line`, or `require_always`, single-line methods will be autocorrected
      # to endless methods if there is only one statement in the body.
      #
      # @example
      #   # bad
      #   def some_method; body end
      #   def link_to(url); {:name => url}; end
      #   def @table.columns; super; end
      #
      #   # good
      #   def self.resource_class=(klass); end
      #   def @table.columns; end
      #   def some_method() = body
      #
      # @example AllowIfMethodIsEmpty: true (default)
      #   # good
      #   def no_op; end
      #
      # @example AllowIfMethodIsEmpty: false
      #   # bad
      #   def no_op; end
      #
      class SingleLineMethods < Base
        include Alignment
        include EndlessMethodBodyHelp
        extend AutoCorrector

        MSG = 'Avoid single-line method definitions.'
        NOT_SUPPORTED_ENDLESS_METHOD_BODY_TYPES = %i[return break next].freeze

        def on_def(node)
          return unless node.single_line?
          return if node.endless?
          return if allow_empty? && !node.body

          add_offense(node) { |corrector| autocorrect(corrector, node) }
        end
        alias on_defs on_def

        private

        def autocorrect(corrector, node)
          return if part_of_ignored_node?(node)

          if correct_to_endless?(node.body)
            correct_to_endless(corrector, node)
          elsif !heredoc_open_before?(node.loc.end.begin)
            correct_to_multiline(corrector, node)
          end
        end

        def allow_empty?
          cop_config['AllowIfMethodIsEmpty']
        end

        def correct_to_endless?(body_node)
          return false if target_ruby_version < 3.0
          return false if disallow_endless_method_style?
          return false unless body_node
          return false if body_node.parent.assignment_method?
          return false if captures_following_code?(body_node.parent)

          !unsupported_endless_method_body?(body_node) && endless_method_body?(body_node)
        end

        # `def foo; bar; end && baz` would become `def foo() = bar && baz`. The same goes for a def
        # that ends an operand, as in `a && def foo; bar; end || baz`.
        def captures_following_code?(node)
          return false unless (parent = node.parent)

          node_end = node.source_range.end_pos
          return captures_following_code?(parent) if parent.source_range.end_pos == node_end

          parent.children.first.equal?(node) && extends_endless_body?(parent, node)
        end

        def extends_endless_body?(parent, node)
          case parent.type
          when :and, :or then parent.logical_operator?
          when :if then parent.ternary?
          when :rescue then same_line?(node, parent.resbody_branches.first) # the modifier form
          else parent.type?(:call, :range)
          end
        end

        def unsupported_endless_method_body?(body_node)
          body_node.basic_conditional? ||
            NOT_SUPPORTED_ENDLESS_METHOD_BODY_TYPES.include?(body_node.type)
        end

        # The body gets parenthesized when it becomes endless, so it is no longer a command.
        def command_body_outside_statement?(body)
          !require_parentheses?(body) && super
        end

        def correct_to_multiline(corrector, node)
          if (body = node.body) && body.begin_type? && body.parenthesized_call?
            break_line_before(corrector, node, body)
          else
            each_part(body) do |part|
              break_line_before(corrector, node, part)
            end
          end

          break_line_before(corrector, node, node.loc.end, indent_steps: 0)

          move_comment(node, corrector)
        end

        def correct_to_endless(corrector, node)
          receiver = node.loc.keyword.end.join(node.loc.name.begin).source.lstrip if node.receiver
          body_source = method_body_source(node.body)
          arguments = endless_arguments(node)
          replacement = "def #{receiver}#{node.method_name}#{arguments} = #{body_source}"

          corrector.replace(node, replacement)
          ignore_node(node)
        end

        def break_line_before(corrector, node, range, indent_steps: 1)
          LineBreakCorrector.break_line_before(
            range: range, node: node, corrector: corrector,
            configured_width: configured_indentation_width, indent_steps: indent_steps
          )
        end

        def each_part(body)
          return unless body

          if body.begin_type?
            body.each_child_node { |part| yield part.source_range }
          else
            yield body.source_range
          end
        end

        def move_comment(node, corrector)
          LineBreakCorrector.move_comment(
            eol_comment: processed_source.comment_at_line(node.source_range.line),
            node: node, corrector: corrector
          )
        end

        def method_body_source(method_body)
          if require_parentheses?(method_body)
            arguments_source = method_body.arguments.map(&:source).join(', ')
            body_source = "#{method_body.method_name}(#{arguments_source})"

            method_body.receiver ? "#{method_body.receiver.source}.#{body_source}" : body_source
          else
            method_body.source
          end
        end

        def require_parentheses?(method_body)
          return false unless method_body.send_type?
          return false if method_body.arithmetic_operation?

          !method_body.arguments.empty? && !method_body.comparison_method?
        end

        def endless_arguments(node)
          arguments = node.arguments
          return '()' if arguments.none?

          arguments.loc.begin ? arguments.source : "(#{arguments.source})"
        end

        def disallow_endless_method_style?
          return true unless config.cop_enabled?('Style/EndlessMethod')

          config.for_cop('Style/EndlessMethod')['EnforcedStyle'] == 'disallow'
        end
      end
    end
  end
end
