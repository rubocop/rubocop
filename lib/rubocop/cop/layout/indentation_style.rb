# frozen_string_literal: true

module RuboCop
  module Cop
    module Layout
      # Checks that the indentation method is consistent.
      # Either tabs only or spaces only are used for indentation.
      #
      # With `EnforcedStyle: tabs`, spaces that follow the indenting tabs are
      # taken to be alignment rather than indentation, and are left alone.
      #
      # @example EnforcedStyle: spaces (default)
      #   # bad
      #   # This example uses a tab to indent bar.
      #   def foo
      #     bar
      #   end
      #
      #   # good
      #   # This example uses spaces to indent bar.
      #   def foo
      #     bar
      #   end
      #
      # @example EnforcedStyle: tabs
      #   # bad
      #   # This example uses spaces to indent bar.
      #   def foo
      #     bar
      #   end
      #
      #   # good
      #   # This example uses a tab to indent bar.
      #   def foo
      #     bar
      #   end
      class IndentationStyle < Base
        include Alignment
        include ConfigurableEnforcedStyle
        include RangeHelp
        extend AutoCorrector

        MSG = '%<type>s detected in indentation.'

        def on_new_investigation
          @hash_element_positions = nil
          literal_ranges = nil

          processed_source.lines.each.with_index(1) do |line, lineno|
            next unless (range = find_offense(line, lineno))

            # Perform costly calculation only when needed.
            literal_ranges ||= literal_ranges_for(processed_source.ast)
            next if in_literal?(literal_ranges, range)

            add_offense(range) { |corrector| autocorrect(corrector, range) }
          end
        end

        private

        def autocorrect(corrector, range)
          if range.source.include?("\t")
            autocorrect_lambda_for_tabs(corrector, range)
          elsif !aligned_hash_element?(range)
            autocorrect_lambda_for_spaces(corrector, range)
          end
        end

        def aligned_hash_element?(range)
          return false unless range.size < configured_indentation_width

          (@hash_element_positions ||= hash_element_positions).include?(range.end_pos)
        end

        def hash_element_positions
          positions = Set.new
          processed_source.ast&.each_node(:hash) do |hash|
            first, *rest = hash.children
            next if rest.empty?

            first_range = first.source_range
            next unless first_range.source_line[0...first_range.column].include?("\t")

            rest.each { |element| positions << element.source_range.begin_pos }
          end
          positions
        end

        def find_offense(line, lineno)
          match = if style == :spaces
                    line.match(/\A\s*\t+/)
                  else
                    line.match(/\A +/)
                  end
          return unless match

          source_range(processed_source.buffer, lineno, match.begin(0)...match.end(0))
        end

        def autocorrect_lambda_for_tabs(corrector, range)
          spaces = ' ' * configured_indentation_width
          corrector.replace(range, range.source.gsub("\t", spaces))
        end

        def autocorrect_lambda_for_spaces(corrector, range)
          corrector.replace(range, range.source.gsub(/\A\s+/) do |match|
            "\t" * (match.size / configured_indentation_width)
          end)
        end

        def in_literal?(ranges, indentation_range)
          ranges.any? { |range| range.contains?(indentation_range) }
        end

        def literal_ranges_for(ast)
          return [] if ast.nil?

          ranges = Set.new
          ast.each_node(:any_str, :any_sym, :regexp) do |node|
            loc = node.location

            if node.any_str_type? && node.heredoc?
              ranges << loc.heredoc_body.join(loc.heredoc_end.begin)
            elsif node.loc?(:begin)
              ranges << loc.expression
            end
          end
          ranges
        end

        def message(_node)
          format(MSG, type: style == :spaces ? 'Tab' : 'Space')
        end
      end
    end
  end
end
