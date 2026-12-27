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
            autocorrect(corrector, node, range, offending_name, preferred_name)
          end
        end

        private

        def offense_range(resbody)
          variable = resbody.exception_variable
          variable.source_range
        end

        # rubocop:disable-next Metrics/CyclomaticComplexity
        def autocorrect(corrector, node, range, offending_name, preferred_name)
          kwbegin_node = node.parent.each_ancestor(:kwbegin).first
          return if kwbegin_node&.parent&.call_type?

          corrector.replace(range, preferred_name)
          # Once the exception variable is reassigned, later references point to a
          # different value, so stop correcting after the reassignment - both in the
          # body and in the code following the `begin`/`rescue`.
          return if correct_node(corrector, node.body, offending_name, preferred_name)
          return unless kwbegin_node

          kwbegin_node.right_siblings.grep(AST::Node).each do |child_node|
            break if correct_node(corrector, child_node, offending_name, preferred_name)
          end
        end

        def variable_name_matches?(node, name)
          if node.masgn_type?
            node.each_descendant(:lvasgn).any? do |lvasgn_node|
              variable_name_matches?(lvasgn_node, name)
            end
          else
            node.name == name
          end
        end

        # Returns the reassignment node once the exception variable is reassigned (a truthy
        # signal to stop correcting later references), or `nil` when no reassignment is found.
        # rubocop:disable-next Metrics/MethodLength
        def correct_node(corrector, node, offending_name, preferred_name)
          return unless node

          node.each_node(:lvar, :lvasgn, :masgn) do |child_node|
            next unless variable_name_matches?(child_node, offending_name)

            if child_node.lvar_type?
              parent_node = child_node.parent
              if parent_node.respond_to?(:value_omission?) && parent_node.value_omission?
                corrector.replace(parent_node.loc.operator, ": #{preferred_name}")
              else
                corrector.replace(child_node, preferred_name)
              end
            end

            if child_node.type?(:masgn, :lvasgn)
              correct_reassignment(corrector, child_node, offending_name, preferred_name)
              return child_node
            end
          end
          nil
        end

        # If the exception variable is reassigned, that assignment needs to be corrected.
        # Further `lvar` nodes will not be corrected though since they now refer to a
        # different variable.
        def correct_reassignment(corrector, node, offending_name, preferred_name)
          correct_node(corrector, node.rhs, offending_name, preferred_name)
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
