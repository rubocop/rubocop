# frozen_string_literal: true

module RuboCop
  module Cop
    class VariableForce
      # A Variable represents existence of a local variable.
      # This holds a variable declaration node and some states of the variable.
      class Variable
        VARIABLE_DECLARATION_TYPES = (VARIABLE_ASSIGNMENT_TYPES + ARGUMENT_DECLARATION_TYPES).freeze

        attr_reader :name, :declaration_node, :scope, :assignments, :references, :captured_by_block

        alias captured_by_block? captured_by_block

        def initialize(name, declaration_node, scope)
          unless VARIABLE_DECLARATION_TYPES.include?(declaration_node.type)
            raise ArgumentError,
                  "Node type must be any of #{VARIABLE_DECLARATION_TYPES}, " \
                  "passed #{declaration_node.type}"
          end

          @name = name.to_sym
          @declaration_node = declaration_node
          @scope = scope

          @assignments = []
          @references = []
          @captured_by_block = false
          @referenced_in_block = false
        end

        def assign(node)
          assignment = Assignment.new(node, self)

          mark_last_as_reassigned!(assignment)

          @assignments << assignment
        end

        def mark_last_as_reassigned!(assignment)
          return if captured_by_block? && !reassignment_trackable?(assignment)
          return unless assignment.branch == @assignments.last&.branch

          @assignments.last&.reassigned!
        end

        # A block may run at any time, any number of times, so once a variable is captured
        # by one, a reassignment usually can't show that the previous value goes unread.
        # It still can when both assignments run in the variable's own scope and no block
        # has read the variable before them: a block that only assigns the variable
        # can't read the value in between.
        def reassignment_trackable?(assignment)
          return false if @referenced_in_block

          last_assignment = @assignments.last
          !last_assignment || (!in_block?(assignment.node) && !in_block?(last_assignment.node))
        end

        def in_block?(node)
          node.each_ancestor.take_while { |ancestor| !ancestor.equal?(@scope.node) }
              .any?(&:any_block_type?)
        end

        def referenced?
          !@references.empty?
        end

        # rubocop:disable-next Metrics/AbcSize, Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity
        def reference!(node)
          reference = Reference.new(node, @scope)
          @references << reference
          consumed_branches = nil

          @assignments.reverse_each do |assignment|
            next if overwritten?(assignment, consumed_branches, node)

            assignment.reference!(node) unless assignment.run_exclusively_with?(reference)

            # Modifier if/unless conditions are special. Assignments made in
            # them do not put the assigned variable in scope to the left of the
            # if/unless keyword. A preceding assignment is needed to put the
            # variable in scope. For this reason we skip to the next assignment
            # here.
            next if in_modifier_conditional?(assignment, node)

            break if !assignment.branch || assignment.branch == reference.branch

            unless assignment.branch.may_run_incompletely? ||
                   exception_may_reach?(assignment.branch, node)
              (consumed_branches ||= Set.new) << assignment.branch
            end
          end
        end

        # Whether a later assignment in the same branch always overwrites the value before the
        # reference. `break` or `next` can still carry it out of a loop to a reference after it,
        # unless a later assignment outside that loop overwrites it.
        def overwritten?(assignment, consumed_branches, reference_node)
          return false unless consumed_branches&.include?(assignment.branch)

          assignment.branch.loop_exits.none? do |exit_node, loop_node|
            !covers?(loop_node, reference_node) && reach?(assignment, exit_node) &&
              consumed_branches.none? { |branch| covers?(branch.child_node, loop_node) }
          end
        end

        # Whether the assigned value can still be in the variable when `break` or `next` runs.
        def reach?(assignment, exit_node)
          return false unless assigned_before?(assignment, exit_node)

          later_assignments = @assignments.drop(@assignments.index(assignment) + 1)
          later_assignments.none? do |later_assignment|
            branch = later_assignment.branch
            assigned_before?(later_assignment, exit_node) &&
              (!branch || covers?(branch.child_node, exit_node))
          end
        end

        def assigned_before?(assignment, exit_node)
          assignment.node.source_range.end_pos <= exit_node.source_range.begin_pos ||
            in_modifier_conditional?(assignment, exit_node)
        end

        def in_modifier_conditional?(assignment, reference_node)
          conditional = modifier_conditional_of(assignment.node)
          return false unless conditional

          # The out-of-scope problem only affects a reference in the modifier body (to the
          # left of the keyword); a reference after the modifier is put in scope by the
          # condition's assignment, so an earlier assignment there is genuinely useless.
          covers?(conditional, reference_node) && !covers?(conditional.condition, reference_node)
        end

        # A branch nested in the main body of `begin` can be cut short by an exception
        # too. An earlier assignment in it is visible to a reference in the `rescue` or
        # `ensure` clause, or after a `rescue` that handles the exception.
        def exception_may_reach?(branch, reference_node)
          branch.each_ancestor.any? do |ancestor|
            next false unless ancestor.may_run_incompletely?
            next false if covers?(ancestor.child_node, reference_node)

            ancestor.control_node.rescue_type? || covers?(ancestor.control_node, reference_node)
          end
        end

        def modifier_conditional_of(node)
          node.each_ancestor(:if, :while, :until).find do |conditional|
            conditional.modifier_form? && covers?(conditional.condition, node)
          end
        end

        def covers?(container, node)
          container.equal?(node) || container.source_range.contains?(node.source_range)
        end

        def capture_with_block!
          @captured_by_block = true
        end

        def reference_in_block!
          @referenced_in_block = true
        end

        # This is a convenient way to check whether the variable is used
        # in its entire variable lifetime.
        # For more precise usage check, refer Assignment#used?.
        #
        # Once the variable is captured by a block, we have no idea
        # when, where, and how many times the block would be invoked.
        # This means we cannot track the usage of the variable.
        # So we consider it's used to suppress false positive offenses.
        def used?
          @captured_by_block || referenced?
        end

        def should_be_unused?
          name.to_s.start_with?('_')
        end

        def argument?
          ARGUMENT_DECLARATION_TYPES.include?(@declaration_node.type)
        end

        def method_argument?
          argument? && @scope.node.any_def_type?
        end

        def block_argument?
          argument? && @scope.node.block_type?
        end

        def keyword_argument?
          %i[kwarg kwoptarg].include?(@declaration_node.type)
        end

        def explicit_block_local_variable?
          @declaration_node.shadowarg_type?
        end
      end
    end
  end
end
