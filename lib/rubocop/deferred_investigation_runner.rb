# frozen_string_literal: true

module RuboCop
  # Coordinates two-phase cross-file investigations when at least one enabled cop
  # overrides {#investigate_deferred}. Phase 1 runs standard per-file inspection
  # (in parallel when `--parallel` is active) and collects serializable deferred
  # records. Phase 2 executes each cop's batch pass in deterministic file order,
  # reconciles `# rubocop:disable` / `Lint/RedundantCopDisableDirective` across
  # combined offenses, applies optional corrections, and streams file reports.
  # @api private
  class DeferredInvestigationRunner
    def initialize(runner, config_store, options, active_cop_names)
      @runner = runner
      @config_store = config_store
      @options = options
      @active_cop_names = active_cop_names
      @phase_one_entries = {}
      @deferred_errors = []
      @emitter = DeferredInvestigation::OffenseEmitter.new(runner, config_store, options)
    end

    def inspect_files(files)
      collect_phase_one(files)
      return report_entries && false if @options[:fail_fast] && phase_one_failed?

      run_deferred_cops
      @runner.errors.concat(@deferred_errors)
      @emitter.apply_corrections
      report_entries && @deferred_errors.empty?
    end

    private

    def collect_phase_one(files)
      on_start = ->(file, _index) { @runner.send(:file_started, file) }
      on_finish = ->(file, index, result) { @phase_one_entries[index] = [file, *result] }

      @runner.send(:run_file_iterator, files, on_start, on_finish) do |file|
        @runner.send(:collect_phase_one_file, file)
      end
    end

    def phase_one_failed?
      @phase_one_entries.each_value.any? { |entry| !entry[2] }
    end

    def run_deferred_cops
      grouped = group_records_by_cop
      (@active_cop_names | grouped.keys).each do |cop_name|
        cop_class = Cop::Registry.global.find_by_cop_name(cop_name)
        next unless cop_class

        invoke_cop_batch(cop_class, grouped[cop_name] || [])
      end
    end

    def group_records_by_cop
      grouped = Hash.new { |h, k| h[k] = [] }
      @phase_one_entries.keys.sort.each do |index|
        @phase_one_entries[index][4].each do |record|
          grouped[record.cop_name] << record
        end
      end
      grouped
    end

    def invoke_cop_batch(cop_class, records)
      cop = cop_class.new(@config_store.for_pwd, @options)
      cop.project_index = @runner.project_index if @runner.project_index
      cop.deferred_reporter = @emitter
      with_cop_error_handling(cop) { cop.investigate_deferred(records) }
    ensure
      cop&.deferred_reporter = nil
    end

    def with_cop_error_handling(cop)
      yield
    rescue StandardError => e
      raise e if @options[:raise_error]

      err = ErrorWithAnalyzedFileLocation.new(cause: e, node: nil, cop: cop)
      raise err if @options[:raise_cop_error]

      @deferred_errors << err
    end

    def report_entries
      all_passed = true
      @phase_one_entries.keys.sort.each do |index|
        file, offenses, _phase_one_passed, problems, _deferred, needs_redundant_check =
          @phase_one_entries[index]

        final_offenses, succeeded = finalize_file_offenses(file, offenses, needs_redundant_check)
        all_passed &&= succeeded
        @runner.send(:report_deferred_file, file, final_offenses, problems)
        break if @options[:fail_fast] && !succeeded
      end
      all_passed
    end

    def finalize_file_offenses(file, immediate_offenses, needs_redundant_check)
      deferred = @emitter.offenses_for(file)
      combined = (immediate_offenses + deferred).compact.sort
      if needs_redundant_check
        combined = @runner.send(:finalize_deferred_redundant_disables, file, combined, deferred)
      end
      combined = combined.reject(&:disabled?) unless @options[:display_suppressed]
      combined = combined.sort.freeze
      succeeded = combined.none? do |offense|
        @runner.send(:considered_failure?, offense) && @runner.send(:offense_displayed?, offense)
      end
      [combined, succeeded]
    end
  end
end
