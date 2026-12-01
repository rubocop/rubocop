# frozen_string_literal: true

module RuboCop
  module Cop
    module Style
      # Checks for redundant escapes inside `Regexp` literals.
      #
      # @example
      #   # bad
      #   %r{foo\/bar}
      #
      #   # good
      #   %r{foo/bar}
      #
      #   # good
      #   /foo\/bar/
      #
      #   # good
      #   %r/foo\/bar/
      #
      #   # good
      #   %r!foo\!bar!
      #
      #   # bad
      #   /a\-b/
      #
      #   # good
      #   /a-b/
      #
      #   # bad
      #   /[\+\-]\d/
      #
      #   # good
      #   /[+\-]\d/
      class RedundantRegexpEscape < Base
        include RangeHelp
        extend AutoCorrector

        MSG_REDUNDANT_ESCAPE = 'Redundant escape inside regexp literal'

        ALLOWED_ALWAYS_ESCAPES = " \n[]^\\#".chars.freeze
        ALLOWED_WITHIN_CHAR_CLASS_METACHAR_ESCAPES = '-'.chars.freeze
        ALLOWED_OUTSIDE_CHAR_CLASS_METACHAR_ESCAPES = '.*+?{}()|$'.chars.freeze
        INTERPOLATION_SIGILS = %w[@ $ {].freeze

        def self.autocorrect_incompatible_with
          [Style::RegexpLiteral]
        end

        def on_regexp(node)
          gap_offset = first_gap_offset(node)
          each_escape(node) do |char, index, within_character_class|
            next if index >= gap_offset
            next if char.valid_encoding? && allowed_escape?(node, char, index,
                                                            within_character_class)

            location = escape_range_at_index(node, index)

            add_offense(location, message: MSG_REDUNDANT_ESCAPE) do |corrector|
              corrector.remove_leading(escape_range_at_index(node, index), 1)
            end
          end
        end

        private

        # Escapes are found in the regexp's parts joined together, which leaves out what lies
        # between them: the `#` of `#@ivar`, `#@@cvar`, `#$gvar` or `#$1`, and the body of a
        # heredoc. Past such a gap, an escape's offset no longer points at it in the source.
        def first_gap_offset(node)
          start = node.loc.begin.end_pos
          position = start
          node.children[0...-1].each do |child|
            range = child.source_range
            return position - start unless range.begin_pos == position

            position = range.end_pos
          end
          Float::INFINITY
        end

        def allowed_escape?(node, char, index, within_character_class)
          # Strictly speaking a few single-letter metachars are currently
          # unnecessary to "escape", e.g. i, E, F, but enumerating them is
          # rather difficult, and their behavior could change over time with
          # different versions of Ruby so that e.g. /\i/ != /i/
          return true if /[[:alnum:]]/.match?(char)
          return true if ALLOWED_ALWAYS_ESCAPES.include?(char) || delimiter?(node, char)
          return true if requires_escape_to_avoid_interpolation?(node, index, char)

          if within_character_class
            ALLOWED_WITHIN_CHAR_CLASS_METACHAR_ESCAPES.include?(char) &&
              !char_class_begins_or_ends_with_escaped_hyphen?(node, index)
          else
            ALLOWED_OUTSIDE_CHAR_CLASS_METACHAR_ESCAPES.include?(char)
          end
        end

        def char_class_begins_or_ends_with_escaped_hyphen?(node, index)
          # The hyphen character is allowed to be escaped within a character class
          # but it's not necessary to escape hyphen if it's the first or last character
          # within the character class. This method checks if that's the case.
          # e.g. "[0-9\\-]" or "[\\-0-9]" would return true
          content = contents_range(node).source

          if content[index + 2] == ']'
            true
          elsif content[index - 1] == '['
            index < 2 || content[index - 2] != '\\'
          else
            false
          end
        end

        def delimiter?(node, char)
          delimiters = [node.loc.begin.source[-1], node.loc.end.source[0]]

          delimiters.include?(char)
        end

        def requires_escape_to_avoid_interpolation?(node, index, escaped_char)
          # Preserve escapes after '#' that would otherwise trigger interpolation:
          # '#{expr}', '#@ivar', '#@@cvar', and '#$gvar', unless that '#' is
          # escaped itself. `index` is relative to the regexp contents, so index
          # into those rather than `node.source` (which also includes the opening
          # delimiter, e.g. `%r{`).
          return false unless index.positive? && INTERPOLATION_SIGILS.include?(escaped_char)

          source = contents_range(node).source
          return false unless source[index - 1] == '#'

          position = index - 2
          position -= 1 while position >= 0 && source[position] == '\\'
          (index - 2 - position).even?
        end

        def each_escape(node)
          node.parsed_tree&.traverse&.reduce(0) do |char_class_depth, (event, expr)|
            yield(expr.text[1], expr.ts, !char_class_depth.zero?) if expr.type == :escape

            if expr.type == :set
              char_class_depth + (event == :enter ? 1 : -1)
            else
              char_class_depth
            end
          end
        end

        def escape_range_at_index(node, index)
          regexp_begin = node.loc.begin.end_pos

          start = regexp_begin + index

          range_between(start, start + 2)
        end
      end
    end
  end
end
