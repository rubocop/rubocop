# frozen_string_literal: true

module RuboCop
  module Cop
    module Naming
      # Makes sure that rescued exception variables are named as
      # expected.
      #
      # Only local variables are checked. An exception assigned to anything else, such as
      # an instance variable, may be read by other code.
      #
      # The `PreferredName` config option takes a `String`. It represents
      # the required name of the variable. Its default is `e`.
      #
      # NOTE: This cop does not consider nested rescues because it cannot
      # guarantee that the variable from the outer rescue is not used within
      # the inner rescue (in which case, changing the inner variable would
      # shadow the outer variable).
      #
      # @example PreferredName: e (default)
      #   # bad
      #   begin
      #     # do something
      #   rescue MyException => exception
      #     # do something
      #   end
      #
      #   # good
      #   begin
      #     # do something
      #   rescue MyException => e
      #     # do something
      #   end
      #
      #   # good
      #   begin
      #     # do something
      #   rescue MyException => _e
      #     # do something
      #   end
      #
      # @example PreferredName: exception
      #   # bad
      #   begin
      #     # do something
      #   rescue MyException => e
      #     # do something
      #   end
      #
      #   # good
      #   begin
      #     # do something
      #   rescue MyException => exception
      #     # do something
      #   end
      #
      #   # good
      #   begin
      #     # do something
      #   rescue MyException => _exception
      #     # do something
      #   end
      #
      class RescuedExceptionsVariableName < Base
        extend AutoCorrector

        MSG = 'Use `%<preferred>s` instead of `%<bad>s`.'

        def on_resbody(node)
          offending_name = variable_name(node)
          return unless offending_name

          # Handle nested rescues by only requiring the outer one to use the
          # configured variable name, so that nested rescues don't use the same
          # variable.
          return if node.each_ancestor(:resbody).any?

          preferred_name = preferred_name(offending_name)
          return if preferred_name.to_sym == offending_name

          # check variable shadowing for exception variable
          return if shadowed_variable_name?(node)

          range = offense_range(node)
          message = message(node)

          add_offense(range, message: message) do |corrector|
            autocorrect(corrector, node, range, preferred_name)
          end
        end

        private

        def offense_range(resbody)
          variable = resbody.exception_variable
          variable.source_range
        end

        def autocorrect(corrector, node, range, preferred_name)
          kwbegin_node = node.parent.each_ancestor(:kwbegin).first
          return if kwbegin_node&.parent&.call_type?
          return unless (references = correctable_references(node, preferred_name.to_sym))

          corrector.replace(range, preferred_name)
          references.each { |reference| correct_reference(corrector, reference, preferred_name) }
        end

        def variables_by_assignment
          @variables_by_assignment ||=
            processed_source.variable_analysis.variables
                            .each_with_object({}.compare_by_identity) do |variable, by_node|
              variable.assignments.each { |assignment| by_node[assignment.node] = variable }
            end
        end

        # Returns the references to rename together with the exception variable, or `nil` when
        # the variable cannot be renamed.
        def correctable_references(resbody, preferred_name)
          return unless (variable = variables_by_assignment[resbody.exception_variable])
          return unless (references = exception_references(resbody, variable))

          nodes = [resbody.exception_variable, *references]
          references unless nodes.any? { |node| name_taken?(preferred_name, variable, node) }
        end

        # Returns `nil` when a reference can read either the exception or a value assigned
        # elsewhere.
        def exception_references(resbody, variable)
          references = references_to(variable, resbody)
          return if used_before?(resbody, variable, references) &&
                    !references.all? { |reference| within?(reference, resbody) }

          return references unless (reassignment = reassignment_after(resbody, variable))
          return if repeated?(reassignment, variable)

          references_until(reassignment, references, resbody)
        end

        # The references in another `rescue` that assigns the variable read its own exception.
        def references_to(variable, resbody)
          variable.references.select(&:explicit?).map(&:node).reject do |reference|
            reference.each_ancestor(:resbody).any? do |ancestor|
              !ancestor.equal?(resbody) && variable_name(ancestor) == variable.name
            end
          end
        end

        def used_before?(resbody, variable, references)
          return true if variable.argument?

          assignments = variable.assignments.reject { |asgn| same_rescue?(asgn, resbody) }
          (assignments.map(&:node) + references).any? { |node| before?(node, resbody) }
        end

        # Once the exception variable is reassigned, later references point to a different
        # value, so they are not corrected.
        def references_until(reassignment, references, resbody)
          references, later_references = references.partition do |reference|
            before?(reference, reassignment) || within?(reference, reassignment)
          end

          references if later_references.empty? || always_runs_after?(reassignment, resbody)
        end

        def reassignment_after(resbody, variable)
          reassignment = variable.assignments.find do |assignment|
            !before?(assignment.node, resbody) && !same_rescue?(assignment, resbody)
          end
          return unless reassignment
          return reassignment.meta_assignment_node if reassignment.multiple_assignment?

          reassignment.node
        end

        # All clauses of a `rescue` which assign the variable are corrected.
        def same_rescue?(assignment, resbody)
          assignment.exception_assignment? && assignment.node.parent.parent.equal?(resbody.parent)
        end

        # A reference in front of a reassignment in a loop runs after it on the next iteration.
        def repeated?(reassignment, variable)
          scope_node = variable.scope.node
          return true if scope_node.loop_keyword? # The whole file is a loop.

          reassignment.each_ancestor.take_while { |node| !node.equal?(scope_node) }
                      .any? { |node| node.loop_keyword? || node.any_block_type? }
        end

        # Whether the preferred name belongs to another variable at the node, or will belong to
        # it after the correction. A `rescue` which only uses it for its own exception doesn't
        # get in the way.
        def name_taken?(name, variable, node)
          namesake = processed_source.variable_analysis.visible_variable(name, node)

          [namesake, *renamed_together_with(variable)].compact.any? do |other|
            !only_used_in_rescue?(other) || rescued_in?(other, node)
          end
        end

        def renamed_together_with(variable)
          variable.scope.variables.values.select do |other|
            !other.equal?(variable) &&
              preferred_name(other.name) == preferred_name(variable.name) &&
              other.assignments.any? { |assignment| outer_rescue?(assignment) }
          end
        end

        def outer_rescue?(assignment)
          assignment.exception_assignment? &&
            assignment.node.parent.each_ancestor(:resbody).none?
        end

        def only_used_in_rescue?(variable)
          !variable.argument? && variable.assignments.all?(&:exception_assignment?) &&
            variable.references.all? { |reference| rescued_in?(variable, reference.node) }
        end

        def rescued_in?(variable, node)
          node.each_ancestor(:resbody).any? do |resbody|
            variables_by_assignment[resbody.exception_variable].equal?(variable)
          end
        end

        def before?(node, other_node)
          node.source_range.begin_pos < other_node.source_range.begin_pos
        end

        def within?(node, other_node)
          node.each_ancestor.any? { |ancestor| ancestor.equal?(other_node) }
        end

        # A conditional reassignment may leave the exception in the variable.
        def always_runs_after?(node, resbody)
          return true if node.equal?(resbody.body)
          return false unless node.parent.type?(:begin, :kwbegin)

          node.parent.equal?(resbody.body) || within?(resbody, node.parent)
        end

        def correct_reference(corrector, node, preferred_name)
          parent_node = node.parent
          if parent_node.respond_to?(:value_omission?) && parent_node.value_omission?
            corrector.replace(parent_node.loc.operator, ": #{preferred_name}")
          else
            corrector.replace(node, preferred_name)
          end
        end

        def preferred_name(variable_name)
          preferred_name = cop_config.fetch('PreferredName', 'e')
          if variable_name.to_s.start_with?('_')
            "_#{preferred_name}"
          else
            preferred_name
          end
        end

        def variable_name(node)
          node.exception_variable.name if node.exception_variable&.lvasgn_type?
        end

        def message(node)
          offending_name = variable_name(node)
          preferred_name = preferred_name(offending_name)
          format(MSG, preferred: preferred_name, bad: offending_name)
        end

        def shadowed_variable_name?(node)
          node.each_descendant(:lvar).any? { |n| n.children.first.to_s == preferred_name(n) }
        end
      end
    end
  end
end
