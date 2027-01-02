# frozen_string_literal: true

module RuboCop
  module Cop
    module Style
      # Enforces using `def self.method_name` or `class << self` to define class methods.
      #
      # @example EnforcedStyle: def_self (default)
      #   # bad
      #   class SomeClass
      #     class << self
      #       attr_accessor :class_accessor
      #
      #       def class_method
      #         # ...
      #       end
      #     end
      #   end
      #
      #   # good
      #   class SomeClass
      #     def self.class_method
      #       # ...
      #     end
      #
      #     class << self
      #       attr_accessor :class_accessor
      #     end
      #   end
      #
      #   # good - contains private method (when `CheckPrivateMethods: false`)
      #   class SomeClass
      #     class << self
      #       attr_accessor :class_accessor
      #
      #       private
      #
      #       def private_class_method
      #         # ...
      #       end
      #     end
      #   end
      #
      # @example CheckPrivateMethods: true
      #   # bad
      #   class SomeClass
      #     class << self
      #       attr_accessor :class_accessor
      #
      #       def class_method
      #         # ...
      #       end
      #
      #       private
      #
      #       def helper
      #         # ...
      #       end
      #     end
      #   end
      #
      #   # good
      #   class SomeClass
      #     class << self
      #       attr_accessor :class_accessor
      #     end
      #
      #     def self.class_method
      #       # ...
      #     end
      #
      #     private_class_method def self.helper
      #       # ...
      #     end
      #   end
      #
      #   # good - contains protected method
      #   class SomeClass
      #     class << self
      #       protected
      #
      #       def protected_class_method
      #         # ...
      #       end
      #     end
      #   end
      #
      # @example EnforcedStyle: self_class
      #   # bad
      #   class SomeClass
      #     def self.class_method
      #       # ...
      #     end
      #   end
      #
      #   # good
      #   class SomeClass
      #     class << self
      #       def class_method
      #         # ...
      #       end
      #     end
      #   end
      #
      class ClassMethodsDefinitions < Base
        include ConfigurableEnforcedStyle
        include CommentsHelp
        include VisibilityHelp
        include RangeHelp
        extend AutoCorrector

        MSG = 'Use `%<preferred>s` to define a class method.'
        MSG_SCLASS = 'Do not define public methods within class << self.'
        MSG_SCLASS_WITH_PRIVATE = 'Do not define methods within class << self.'

        def on_sclass(node)
          return unless def_self_style? && node.identifier.self_type?

          entries = method_entries(node)
          return unless extractable_entries?(entries)

          add_offense(node, message: offense_message(entries)) do |corrector|
            next unless correctable_sclass?(node)

            autocorrect_sclass(node, entries, corrector)
            ignore_node(node)
          end
        end

        def on_defs(node)
          return if def_self_style?
          return unless node.receiver.self_type?

          message = format(MSG, preferred: 'class << self')
          add_offense(node, message: message)
        end

        private

        def def_self_style?
          style == :def_self
        end

        def extractable_entries?(entries)
          entries.any? && entries.all? { |stmt, def_node| allowed_entry?(stmt, def_node) }
        end

        def offense_message(entries)
          if entries.all? { |_stmt, def_node| node_visibility(def_node) == :public }
            MSG_SCLASS
          else
            MSG_SCLASS_WITH_PRIVATE
          end
        end

        def allowed_entry?(stmt, def_node)
          return false unless on_own_lines?(stmt.source_range)

          visibility = node_visibility(def_node)
          visibility == :public || (cop_config['CheckPrivateMethods'] && visibility == :private)
        end

        def sclass_statements(sclass_node)
          sclass_def = sclass_node.body
          return [] unless sclass_def

          sclass_def.begin_type? ? sclass_def.children : [sclass_def]
        end

        def method_entries(sclass_node)
          sclass_statements(sclass_node).filter_map do |stmt|
            if stmt.def_type?
              [stmt, stmt]
            elsif visibility_inline_on_def?(stmt)
              [stmt, stmt.first_argument]
            end
          end
        end

        def on_own_lines?(range)
          no_code_before?(range) && no_code_after?(range)
        end

        def no_code_before?(range)
          /\A[\s;]*\z/.match?(processed_source.lines[range.line - 1][0...range.column])
        end

        def no_code_after?(range)
          trailing = processed_source.lines[range.last_line - 1][range.last_column..].to_s.strip
          trailing = trailing.sub(/\A;+\s*/, '')

          trailing.empty? || trailing.start_with?('#')
        end

        def correctable_sclass?(node)
          return false if inside_corrected_sclass?(node)

          body = node.body
          return true if body.def_type? && !body.endless?

          last = body.begin_type? ? body.children.last : body
          value_preserved = last.def_type? && node_visibility(last) == :public
          statement_position?(node, value_preserved: value_preserved)
        end

        def inside_corrected_sclass?(node)
          node.each_ancestor(:sclass).any? { |ancestor| ignored_node?(ancestor) }
        end

        def statement_position?(node, value_preserved:)
          parent = node.parent
          return true unless parent

          if parent.type?(:begin, :kwbegin)
            return true unless parent.children.last.equal?(node)
          else
            return false unless body_position?(node, parent)
            return value_preserved if parent.type?(:any_def, :any_block)
          end

          value_preserved || statement_position?(parent, value_preserved: false)
        end

        def body_position?(node, parent)
          if parent.if_type?
            !parent.ternary? && !parent.modifier_form? && !parent.condition.equal?(node)
          elsif parent.type?(:class, :module, :sclass, :any_block, :any_def)
            parent.body.equal?(node) && !(parent.any_def_type? && parent.endless?)
          end
        end

        def autocorrect_sclass(node, entries, corrector)
          stmts = sclass_statements(node)
          extracted_stmts = entries.to_set(&:first)
          names = entries.to_set { |_stmt, def_node| def_node.method_name }
          visibilities = partition_visibility_statements(stmts, extracted_stmts, names)
          all_removed = extracted_stmts | visibilities.first

          remove_all = stmts.all? { |stmt| all_removed.include?(stmt) }
          rewritten_defs = collect_rewritten_defs(node, entries, remove_all, corrector)

          apply_sclass_correction(
            node, corrector, rewritten_defs, remove_all: remove_all, visibilities: visibilities
          )
        end

        def collect_rewritten_defs(node, entries, remove_all, corrector)
          entries.map do |stmt, def_node|
            range, source = extract_def_from_sclass(stmt, def_node, node)
            corrector.remove(range) unless remove_all
            source
          end
        end

        def apply_sclass_correction(node, corrector, rewritten_defs, remove_all:, visibilities:)
          if remove_all
            corrector.remove(node)
            rewritten_defs.first&.strip!
          else
            cleanup_remaining_visibilities(corrector, *visibilities)
            corrector.insert_after(node, "\n")
          end

          corrector.insert_after(node, rewritten_defs.join("\n"))
        end

        def cleanup_remaining_visibilities(corrector, removed_visibilities, updated_visibilities)
          removed_visibilities.each { |stmt| remove_visibility_statement(stmt, corrector) }
          updated_visibilities.each do |stmt, kept_args|
            corrector.replace(stmt, "#{stmt.method_name} #{kept_args.map(&:source).join(', ')}")
          end
        end

        def partition_visibility_statements(stmts, extracted_stmts, names)
          removed, updated = partition_symbol_visibilities(stmts, names)
          stmts.each_with_index do |stmt, idx|
            next unless visibility_block?(stmt)
            next unless block_modifier_unused?(stmts, idx, extracted_stmts, removed)

            removed << stmt
          end

          [removed, updated]
        end

        def partition_symbol_visibilities(stmts, names)
          removed = Set.new
          updated = []
          stmts.each do |stmt|
            next unless visibility_modifier_with_symbols?(stmt)

            kept = stmt.arguments.reject { |arg| arg.sym_type? && names.include?(arg.value) }
            if kept.empty?
              removed << stmt
            elsif kept.size < stmt.arguments.size
              updated << [stmt, kept]
            end
          end
          [removed, updated]
        end

        def visibility_modifier_with_symbols?(stmt)
          stmt.send_type? &&
            stmt.receiver.nil? &&
            %i[private public].include?(stmt.method_name) &&
            !stmt.arguments.empty? &&
            stmt.arguments.all?(&:sym_type?)
        end

        def block_modifier_unused?(stmts, idx, extracted_stmts, removed)
          stmts[(idx + 1)..].each do |following|
            break if visibility_block?(following)
            return false unless extracted_stmts.include?(following) || removed.include?(following)
          end

          true
        end

        def remove_visibility_statement(stmt, corrector)
          range = stmt.source_range
          trailing = processed_source.lines[range.last_line - 1][range.last_column..].to_s
          if on_own_lines?(range) && trailing.strip.empty?
            corrector.remove(range_by_whole_lines(range, include_final_newline: true))
          else
            corrector.remove(range)
          end
        end

        def extract_def_from_sclass(stmt, def_node, sclass_node)
          range = source_range_with_comment(stmt)
          source = prefix_def_with_self(range, stmt, def_node)
          source = source.gsub(/^ {#{stmt.loc.column - sclass_node.loc.column}}/, '')
          [range, source.chomp]
        end

        # Splice in `self.` (and `private_class_method ` when private) at the actual keyword rather
        # than substituting the first textual `def <name>`, which may appear inside a comment.
        def prefix_def_with_self(range, stmt, def_node)
          start_offset = def_replacement_start(stmt, def_node) - range.begin_pos
          name_end_offset = def_node.loc.name.end_pos - range.begin_pos
          prefix = node_visibility(def_node) == :private ? 'private_class_method ' : ''

          source = range.source.dup
          source[start_offset...name_end_offset] = "#{prefix}def self.#{def_node.method_name}"
          source
        end

        def def_replacement_start(stmt, def_node)
          stmt.send_type? ? stmt.loc.selector.begin_pos : def_node.loc.keyword.begin_pos
        end
      end
    end
  end
end
