# frozen_string_literal: true

module RuboCop
  module DeferredInvestigation
    # Builds `RuboCop::Cop::Offense` instances and collates optional autocorrect
    # edits from Phase 2 (`#investigate_deferred`) back onto individual files.
    # @api private
    class OffenseEmitter
      def initialize(runner, config_store, options)
        @runner = runner
        @config_store = config_store
        @options = options
        @seen_locations = Hash.new { |h, k| h[k] = Set.new }
        @added_offenses_by_file = Hash.new { |h, k| h[k] = [] }
        @correctors_by_file = {}
        @buffers = {}
        @processed_sources = {}
        @cops_by_config = {}.compare_by_identity
      end

      def offenses_for(file)
        @added_offenses_by_file[file]
      end

      def corrected_file?(file)
        @correctors_by_file.key?(file)
      end

      def add_offense(coordinator_cop, target, message: nil, severity: nil, &block)
        record, from_hash = normalize_target(coordinator_cop, target)
        file_cop = cop_for_file(coordinator_cop.class, record.file)
        return nil unless eligible_target?(coordinator_cop, file_cop, record, from_hash)

        range = range_for_record(record)
        build_offense(file_cop, record, range, message, severity, &block).tap do |offense|
          @added_offenses_by_file[record.file] << offense
        end
      end

      def apply_corrections
        @correctors_by_file.each do |file, corrector|
          next if corrector.empty?

          write_corrected_source(file, corrector.rewrite)
          @buffers.delete(file)
          @processed_sources.delete(file)
        end
      end

      private

      def eligible_target?(coordinator_cop, file_cop, record, from_hash)
        return false if from_hash && !file_cop.relevant_file?(record.file)

        unless @seen_locations[coordinator_cop.cop_name].add?(
          [record.file, record.begin_pos, record.end_pos]
        )
          return false
        end

        true
      end

      def normalize_target(cop, target)
        return [target, false] if target.is_a?(Cop::DeferredInvestigation::Record)
        unless target.is_a?(Hash)
          raise ArgumentError, "Expected Record or Hash, got #{target.inspect}"
        end

        file = target[:file] || target['file']
        raise ArgumentError, 'Deferred offense Hash target must include :file' unless file

        [build_record_from_hash(cop, file, target), true]
      end

      def build_record_from_hash(cop, file, target)
        begin_pos, end_pos, line = resolve_hash_span(file, target)
        Cop::DeferredInvestigation::Record.new(
          cop_name: cop.cop_name,
          file: file,
          begin_pos: begin_pos,
          end_pos: end_pos,
          line: line,
          last_line: line,
          disabled: nil,
          severity: target[:severity],
          data: target[:data]
        )
      end

      def resolve_hash_span(file, target)
        if target[:begin_pos] && target[:end_pos]
          line = buffer_for(file).line_for_position(target[:begin_pos])
          [target[:begin_pos], target[:end_pos], line]
        elsif target[:line]
          range = buffer_for(file).line_range(target[:line])
          [range.begin_pos, range.end_pos, target[:line]]
        else
          [nil, nil, 1]
        end
      end

      def range_for_record(record)
        return Cop::Offense::NO_LOCATION if record.global?

        Parser::Source::Range.new(buffer_for(record.file), record.begin_pos, record.end_pos)
      end

      def build_offense(file_cop, record, range, message, severity, &block)
        disabled, justification = resolve_suppression(file_cop, record, range)
        status, corrector = resolve_correction(file_cop, record, range, disabled, &block)
        resolved_severity = severity || record.severity || file_cop.send(:find_severity, range, nil)
        resolved_message = file_cop.send(:find_message, range, message)

        Cop::Offense.new(
          resolved_severity, range, resolved_message, file_cop.cop_name,
          status, corrector, justification: justification
        )
      end

      def resolve_suppression(file_cop, record, range)
        return [record.disabled?, record.justification] unless record.disabled.nil?

        return [!enabled_at_line?(file_cop, record.file, 1), nil] if record.global?

        disabled = !enabled_at_lines?(file_cop, record.file, range)
        [disabled, (disabled ? justification_for(file_cop, record.file, range) : nil)]
      end

      def resolve_correction(file_cop, record, range, disabled, &block)
        return [:disabled, nil] if disabled
        return [:unsupported, nil] unless block && !record.global?

        corrector = build_corrector(file_cop, record.file, range, &block)
        if corrector && file_cop.autocorrect?
          merge_file_corrector(record.file, corrector)
          [:corrected, corrector]
        else
          [status_without_autocorrect(file_cop, corrector), corrector]
        end
      end

      def merge_file_corrector(file, corrector)
        @correctors_by_file[file] ||= Cop::Corrector.new(buffer_for(file))
        @correctors_by_file[file].import!(corrector)
      end

      def build_corrector(file_cop, file, range)
        corrector = Cop::Corrector.new(buffer_for(file))
        yield corrector, range
        return nil if corrector.empty?
        unless file_cop.class.support_autocorrect?
          raise "The Cop #{file_cop.name} must `extend AutoCorrector` to be able to autocorrect"
        end

        corrector
      end

      def status_without_autocorrect(file_cop, corrector)
        if corrector && (file_cop.always_autocorrect? ||
                         (file_cop.contextual_autocorrect? &&
                          !file_cop.send(:contextual_autocorrect_held_back?)))
          :uncorrected
        else
          :unsupported
        end
      end

      def cop_for_file(cop_class, file)
        config = @config_store.for_file(file)
        cache = (@cops_by_config[cop_class] ||= {}.compare_by_identity)
        cache[config] ||= cop_class.new(config, @options)
      end

      def buffer_for(file)
        @buffers[file] ||= begin
          source = @runner.send(:current_source_for_deferred, file)
          Parser::Source::Buffer.new(file, source: source)
        end
      end

      def processed_source_for(file)
        @processed_sources[file] ||= @runner.send(
          :get_processed_source, file, nil,
          source: @options[:diff] ? @runner.send(:current_diff_target, file) : nil
        )
      end

      def enabled_at_line?(file_cop, file, line)
        return true if @options[:ignore_disable_comments]

        processed_source_for(file).comment_config.cop_enabled_at_line?(file_cop, line)
      end

      def enabled_at_lines?(file_cop, file, range)
        return true if @options[:ignore_disable_comments]

        processed_source_for(file).comment_config.cop_enabled_at_lines?(
          file_cop, range.first_line, range.last_line
        )
      end

      def justification_for(file_cop, file, range)
        ranges = processed_source_for(file).comment_config
                                           .cop_disabled_line_ranges[file_cop.cop_name]
        covering = ranges&.find do |disabled_range|
          disabled_range.end >= range.first_line && disabled_range.begin <= range.last_line
        end
        covering.directive.reason if covering.respond_to?(:directive)
      end

      def write_corrected_source(file, new_source)
        if @options[:stdin]
          @options[:stdin] = new_source
        elsif @options[:diff]
          @runner.send(:record_diff, file, buffer_for(file).source, new_source)
        else
          Util.replace_file_contents(file, new_source)
        end
      end
    end
  end
end
