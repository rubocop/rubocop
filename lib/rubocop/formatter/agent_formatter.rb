# frozen_string_literal: true

module RuboCop
  module Formatter
    # This formatter is meant for AI coding agents, which pay for every
    # character of output with their context. It prints one line per offense,
    # with nothing an agent can't act on: no progress, no source excerpts, no
    # colors, and no offenses that autocorrection has already fixed.
    class AgentFormatter < SimpleTextFormatter
      def report_file(file, offenses)
        path = smart_path(file)

        offenses.each do |offense|
          next if fixed?(offense)

          output.puts "#{path}:#{offense.line}:#{offense.real_column}: " \
                      "#{offense.severity.name}: #{message(offense)}"
        end
      end

      def report_summary(*counts)
        output.puts summary(*counts)
      end

      private

      # An offense that `--disable-uncorrectable` hid behind a todo comment is
      # still in the code, so it stays in the report.
      def fixed?(offense)
        offense.corrected? && !offense.corrected_with_todo?
      end

      # The cop name is what an agent passes to `--explain` or puts in a
      # directive, so it's there even when `DisplayCopNames` is off.
      def message(offense)
        message = offense.message.tr("\n", ' ')
        message = "#{offense.cop_name}: #{message}" unless message.start_with?(offense.cop_name)
        note = note(offense)

        note ? "#{message} [#{note}]" : message
      end

      def note(offense)
        if offense.disabled?
          'suppressed'
        elsif offense.corrected_with_todo?
          'todo'
        elsif offense.correctable?
          correction_note(offense)
        end
      end

      # Autocorrection that has just run leaves nothing to say about what it
      # tried: an offense it left in place needs another kind of fix.
      def correction_note(offense)
        if offense.correction_safe
          'correctable' unless @options[:autocorrect]
        elsif !@options[:autocorrect] || @options[:safe_autocorrect]
          'correctable with -A'
        end
      end

      # The summary line is shared with the simple formatter, which colors it.
      def rainbow
        @rainbow ||= Rainbow.new.tap { |rainbow| rainbow.enabled = false }
      end
    end
  end
end
