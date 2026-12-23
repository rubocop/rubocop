# frozen_string_literal: true

module RuboCop
  module Cop
    module Style
      # Checks whether the block parameters of a single-line
      # method accepting a block match the names specified via configuration.
      #
      # For instance one can configure `reduce`(`inject`) to use |a, e| as
      # parameters.
      #
      # Configuration option: Methods
      # Should be set to use this cop. `Array` of hashes, where each key is the
      # method name and value - array of argument names.
      #
      # @example Methods: [{reduce: %w[a b]}]
      #   # bad
      #   foo.reduce { |c, d| c + d }
      #   foo.reduce { |_, _d| 1 }
      #
      #   # good
      #   foo.reduce { |a, b| a + b }
      #   foo.reduce { |a, _b| a }
      #   foo.reduce { |a, (id, _)| a + id }
      #   foo.reduce { true }
      #
      #   # good
      #   foo.reduce do |c, d|
      #     c + d
      #   end
      class SingleLineBlockParams < Base
        include Duplication
        extend AutoCorrector

        MSG = 'Name `%<method>s` block params `|%<params>s|`.'

        def on_block(node) # rubocop:disable InternalAffairs/NumblockHandler, InternalAffairs/ItblockHandler -- checks block parameter names
          return unless node.single_line?

          return unless eligible_method?(node)
          return unless eligible_arguments?(node)

          method_name = node.method_name
          return if args_match?(method_name, node.arguments)

          names = preferred_names(node)
          message = format(MSG, method: method_name, params: names.join(', '))

          add_offense(node.arguments, message: message) do |corrector|
            autocorrect(corrector, node, names)
          end
        end

        private

        def preferred_names(node)
          node.arguments.zip(target_args(node.method_name)).map do |arg, name|
            arg.source.start_with?('_') ? :"_#{name}" : name.to_sym
          end
        end

        def autocorrect(corrector, node, names)
          return if part_of_ignored_node?(node)
          return if duplicates?(names) || duplicates?(node.arguments.map(&:name))

          replacements = parameter_replacements(node, names)
          return if conflicting_names?(node.body, replacements)

          # A nested correction must check for capture against the new outer names on the next pass.
          ignore_node(node)
          replacements.each { |usage, name| replace_name(corrector, usage, name) }
        end

        def parameter_replacements(node, names)
          variables = block_variables(node)
          node.arguments.zip(names).each_with_object({}.compare_by_identity) do |(arg, name), edits|
            next if arg.name == name

            parameter_usages(variables.fetch(arg.name)).each { |usage| edits[usage] = name }
          end
        end

        def block_variables(node)
          scopes = processed_source.variable_analysis.scopes
          scopes.find { |scope| scope.node.equal?(node) }.variables
        end

        def parameter_usages(variable)
          reads = variable.references.map(&:node).select(&:lvar_type?)
          writes = variable.assignments.map(&:node).select(&:lvasgn_type?)
          [variable.declaration_node, *reads, *writes]
        end

        # @!method local_name(node)
        def_node_matcher :local_name, <<~PATTERN
          {(send nil? $_ ...) ({argument lvar lvasgn} $_ ...)}
        PATTERN

        # @!method indirect_binding?(node)
        def_node_matcher :indirect_binding?, <<~PATTERN
          {match_var match_with_lvasgn (send _ :binding)}
        PATTERN

        def conflicting_names?(body, replacements)
          return false unless body

          names = replacements.values.uniq
          body.each_node.any? do |child|
            indirect_binding?(child) ||
              (!replacements.key?(child) && names.include?(local_name(child)))
          end
        end

        def replace_name(corrector, usage, name)
          if usage.parent.pair_type? && usage.parent.value_omission?
            corrector.insert_after(usage.parent.loc.operator, " #{name}")
          else
            corrector.replace(usage.loc.name, name.to_s)
          end
        end

        def eligible_arguments?(node)
          return false unless node.arguments? && node.arguments.to_a.all?(&:arg_type?)

          node.arguments.size <= target_args(node.method_name).size
        end

        def eligible_method?(node)
          node.receiver && method_names.include?(node.method_name)
        end

        def methods
          cop_config['Methods']
        end

        def method_names
          @method_names ||= methods.map { |method| method_name(method).to_sym }.freeze
        end

        def method_name(method)
          method.keys.first
        end

        def target_args(method_name)
          method_name = method_name.to_s
          method_hash = methods.find { |m| method_name(m) == method_name }
          method_hash[method_name]
        end

        def args_match?(method_name, args)
          actual_args = args.to_a.flat_map(&:to_a)

          # Prepending an underscore to mark an unused parameter is allowed, so
          # we remove any leading underscores before comparing.
          actual_args_no_underscores = actual_args.map { |arg| arg.to_s.sub(/^_+/, '') }

          # Allow the arguments if the names match but not all are given
          expected_args = target_args(method_name).first(actual_args_no_underscores.size)
          actual_args_no_underscores == expected_args
        end
      end
    end
  end
end
