# frozen_string_literal: true

module RuboCop
  class CommentConfig
    # A disabled line range that remembers the directive comment that opened
    # it. Value-equal to a plain `Range`, so consumers comparing or hashing
    # ranges are unaffected.
    #
    # The directive is set in `.new` rather than `#initialize` because
    # TruffleRuby's `Range.new` does not call a subclass's `#initialize`
    # and takes a third argument as `exclude_end`.
    # @api private
    class DirectiveRange < Range
      attr_reader :directive

      def self.new(first_line, last_line, directive)
        range = super(first_line, last_line)
        range.instance_variable_set(:@directive, directive)
        range
      end
    end

    # The per-cop state accumulated while analyzing directives: the disabled
    # ranges so far, plus the line and directive of the currently open
    # disable, if any.
    # @api private
    CopAnalysis = Struct.new(:line_ranges, :start_line_number, :start_directive) do
      # The open range (if any) closed at the given line, appended to the
      # accumulated ranges, each remembering the directive that opened it.
      # Closing above the opening line (e.g. a `pop` directly below a
      # statement whose disable a `next +Cop` suspended) yields no range.
      def close(line)
        return line_ranges if !start_line_number || line < start_line_number

        line_ranges + [DirectiveRange.new(start_line_number, line, start_directive)]
      end
    end
  end
end
