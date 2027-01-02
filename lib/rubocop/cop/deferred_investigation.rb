# frozen_string_literal: true

module RuboCop
  module Cop
    # Support for two-phase deferred, batched investigations across multiple files.
    #
    # Cops opt in automatically by defining {#investigate_deferred} (or overriding
    # {.support_deferred_investigation?}). During per-file traversal (Phase 1,
    # which still runs in parallel across workers under `--parallel`), cops call
    # {#defer_investigation} to enqueue Marshal-serializable records anchored to
    # source ranges (or global file scope). After all target files complete
    # Phase 1, RuboCop invokes {#investigate_deferred} once with all records in
    # deterministic file order so the cop can perform a single batched query or
    # cross-file pass and report findings via {#add_deferred_offense}.
    module DeferredInvestigation
      # Serializable per-occurrence payload captured during Phase 1 traversal.
      # Using `Struct` keeps records lightweight and safe for `--parallel` IPC.
      Record = Struct.new(
        :cop_name,
        :file,
        :begin_pos,
        :end_pos,
        :line,
        :last_line,
        :disabled,
        :justification,
        :severity,
        :data,
        keyword_init: true
      ) do
        alias_method :disabled?, :disabled

        def global?
          begin_pos.nil?
        end
      end

      # @api private
      attr_writer :deferred_reporter

      # Override in a cop subclass to process all deferred records collected across
      # inspected files in a single batched pass after Phase 1 completes.
      #
      # @param _records [Array<DeferredInvestigation::Record>]
      # @return [void]
      # @api public
      def investigate_deferred(_records)
        # No-op by default; overriding opts the cop into two-phase execution.
      end

      # Enqueues a deferred investigation item anchored to `node_or_range` (or to
      # the file globally when `node_or_range` is `nil`) during Phase 1 so it can
      # be evaluated in a single cross-file batch in {#investigate_deferred}.
      #
      # @param node_or_range [RuboCop::AST::Node, Parser::Source::Range, nil]
      # @param data [Object] Marshal-serializable payload passed to {#investigate_deferred}
      # @param severity [Symbol, nil] optional override severity
      # @return [DeferredInvestigation::Record]
      # @api public
      def defer_investigation(node_or_range = nil, data: nil, severity: nil)
        record = deferred_location(node_or_range, data: data, severity: severity)
        current_deferred_investigations << record
        record
      end

      # Captures a serializable location record without enqueueing it directly, so
      # a cop can embed multiple candidate locations inside another {#defer_investigation}
      # payload (for example, declarations and references built in one per-file pass).
      #
      # @return [DeferredInvestigation::Record]
      # @api public
      def deferred_location(node_or_range = nil, data: nil, severity: nil)
        return build_global_deferred_record(data: data, severity: severity) unless node_or_range

        build_range_deferred_record(range_from_node_or_range(node_or_range), data, severity)
      end

      # Reports an offense from inside {#investigate_deferred}, respecting inline
      # `# rubocop:disable` comments, per-directory severity/config, formatting,
      # and optional autocorrection blocks.
      #
      # @param target [DeferredInvestigation::Record, Hash]
      # @param message [String, nil]
      # @param severity [Symbol, nil]
      # @yield [corrector, range] optional autocorrection block
      # @return [Offense, nil]
      # @api public
      def add_deferred_offense(target, message: nil, severity: nil, &block)
        unless @deferred_reporter
          raise RuboCop::Error, "#{__method__} may only be called inside #investigate_deferred"
        end

        @deferred_reporter.add_offense(self, target, message: message, severity: severity, &block)
      end

      private

      def current_deferred_investigations
        @current_deferred_investigations ||= []
      end

      def build_range_deferred_record(raw_range, data, severity)
        original_range = range_for_original(raw_range)
        disabled = !enabled_lines?(raw_range)

        Record.new(
          cop_name: name,
          file: original_range.source_buffer.name || processed_source.path,
          begin_pos: original_range.begin_pos,
          end_pos: original_range.end_pos,
          line: original_range.line,
          last_line: original_range.last_line,
          disabled: disabled,
          justification: disabled ? suppression_reason(raw_range) : nil,
          severity: find_severity(raw_range, severity),
          data: data
        )
      end

      def build_global_deferred_record(data:, severity:)
        Record.new(
          cop_name: name,
          file: processed_source.path,
          begin_pos: nil,
          end_pos: nil,
          line: 1,
          last_line: 1,
          disabled: !enabled_line?(1),
          justification: nil,
          severity: find_severity(nil, severity),
          data: data
        )
      end
    end
  end
end
