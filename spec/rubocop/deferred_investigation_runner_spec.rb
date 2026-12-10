# frozen_string_literal: true

require 'json'

RSpec.describe RuboCop::DeferredInvestigationRunner, :isolated_environment, :restore_registry do
  include FileHelper

  include_context 'mock console output'

  def create_sample_config(extra_yaml = '')
    create_file('.rubocop.yml', <<~YAML)
      AllCops:
        DisabledByDefault: true
      Custom/DeferredCheck:
        Enabled: true
      Lint/RedundantCopDisableDirective:
        Enabled: true
      #{extra_yaml}
    YAML
  end

  def run_runner(paths, options = {})
    config_store = RuboCop::ConfigStore.new
    runner = RuboCop::Runner.new(options, config_store)
    result = runner.run(paths)
    [result, runner]
  end

  def json_report(paths, options = {})
    out = File.join(Dir.pwd, 'report.json')
    passed, runner = run_runner(paths, options.merge(formatters: [['json', out]]))
    [passed, runner, JSON.parse(File.read(out))]
  end

  let(:batch_calls) { [] }

  before { create_sample_config }

  describe 'batching and cross-file reporting' do
    before do
      calls = batch_calls
      stub_cop_class('Custom::DeferredCheck') do
        define_method(:on_str) do |node|
          defer_investigation(node, data: { value: node.value, pid: Process.pid })
        end

        define_method(:investigate_deferred) do |records|
          calls << records
          broken = records.map { |r| r.data[:value] }.select { |v| v.start_with?('bad:') }.uniq
          records.each do |record|
            next unless broken.include?(record.data[:value])

            add_deferred_offense(record, message: "Bad deferred value `#{record.data[:value]}`.")
          end
        end
      end

      create_file('lib/a.rb', "x = 'ok'\ny = 'bad:first'\n")
      create_file('lib/b.rb', "z = 'bad:second'\n")
      create_file('lib/c.rb', "w = 'fine'\n")
    end

    it 'invokes investigate_deferred once across all files' do
      run_runner(%w[lib], cache: 'false')
      expect(batch_calls.size).to eq(1)
    end

    it 'passes records from every inspected file in deterministic file order' do
      run_runner(%w[lib], cache: 'false')
      expect(batch_calls.first.map { |r| File.basename(r.file) }).to eq(%w[a.rb a.rb b.rb c.rb])
    end

    it 'assigns deferred offenses back onto their originating files and lines' do
      passed, _runner, data = json_report(%w[lib], cache: 'false')
      lines = ->(offenses) { offenses.map { |o| o['location']['line'] } }
      reported = data['files'].to_h { |f| [f['path'], lines.call(f['offenses'])] }

      expect([passed, reported])
        .to eq([false, { 'lib/a.rb' => [2], 'lib/b.rb' => [1], 'lib/c.rb' => [] }])
    end

    if RUBY_ENGINE == 'ruby' && !RuboCop::Platform.windows?
      it 'collects Phase 1 data across forked --parallel workers and batches in parent' do
        create_file('lib/d.rb', "k = 'bad:fourth'\n")
        passed, _runner, data = json_report(%w[lib], parallel: true, cache: 'false')
        worker_pids = batch_calls.first.map { |r| r.data[:pid] }.uniq

        expect([passed, batch_calls.size, worker_pids.include?(Process.pid), data['files'].size])
          .to eq([false, 1, false, 4])
      end
    end
  end

  describe 'suppression directives and Lint/RedundantCopDisableDirective' do
    before do
      stub_cop_class('Custom::DeferredCheck') do
        def on_str(node)
          defer_investigation(node, data: node.value)
        end

        def investigate_deferred(records)
          records.each do |record|
            next unless record.data.start_with?('bad:')

            add_deferred_offense(record, message: "Bad: #{record.data}")
          end
        end
      end
    end

    it 'suppresses deferred offenses disabled inline without flagging redundant disables' do
      create_file('lib/suppressed.rb', <<~RUBY)
        # rubocop:disable Custom/DeferredCheck -- expected exception
        x = 'bad:suppressed'
        # rubocop:enable Custom/DeferredCheck
      RUBY
      passed, _runner, data = json_report(%w[lib/suppressed.rb], cache: 'false')

      expect([passed, data['files'].first['offenses']]).to eq([true, []])
    end

    it 'preserves disabled offenses and reasons when --display-suppressed is enabled' do
      create_file('lib/suppressed.rb', <<~RUBY)
        # rubocop:disable Custom/DeferredCheck -- tracked debt
        x = 'bad:suppressed'
        # rubocop:enable Custom/DeferredCheck
      RUBY
      opts = { cache: 'false', display_suppressed: true }
      passed, _runner, data = json_report(%w[lib/suppressed.rb], opts)

      details = data['files'].first['offenses'].map { |o| [o['cop_name'], o['justification']] }
      expect([passed, details]).to eq([true, [['Custom/DeferredCheck', 'tracked debt']]])
    end

    it 'flags # rubocop:disable directives that turn out unused after Phase 2' do
      create_file('lib/unused_disable.rb', <<~RUBY)
        # rubocop:disable Custom/DeferredCheck
        x = 'clean'
        # rubocop:enable Custom/DeferredCheck
      RUBY
      passed, _runner, data = json_report(%w[lib/unused_disable.rb], cache: 'false')

      expect([passed, data['files'].first['offenses'].map { |o| o['cop_name'] }])
        .to eq([false, ['Lint/RedundantCopDisableDirective']])
    end
  end

  describe 'cross-file hash targets, autocorrect, options, and error handling' do
    it 'supports cross-file analysis via deferred_location and Hash targets' do
      stub_cop_class('Custom::DeferredCheck') do
        def on_def(node)
          defer_investigation(node, data: { kind: :def, name: node.method_name })
        end

        def on_send(node)
          defer_investigation(node, data: { kind: :call, name: node.method_name })
        end

        def investigate_deferred(records)
          called = records.filter_map { |r| r.data[:name] if r.data[:kind] == :call }
          records.each do |rec|
            next unless rec.data[:kind] == :def && !called.include?(rec.data[:name])

            add_deferred_offense({ file: rec.file, line: rec.line }, message: 'Unused helper.')
          end
        end
      end
      create_file('lib/defs.rb', "def used_fn; end\ndef orphan_fn; end\n")
      create_file('lib/caller.rb', "used_fn\n")
      _passed, _runner, data = json_report(%w[lib], cache: 'false')
      defs_entry = data['files'].find { |f| f['path'] == 'lib/defs.rb' }

      expect(defs_entry['offenses'].map { |o| o['location']['line'] }).to eq([2])
    end

    it 'respects per-directory configuration severity overrides for deferred offenses' do
      stub_cop_class('Custom::DeferredCheck') do
        def on_str(node)
          defer_investigation(node, data: node.value)
        end

        def investigate_deferred(records)
          records.each { |r| add_deferred_offense(r, message: 'Flagged.') }
        end
      end
      create_file('lib/sub/.rubocop.yml',
                  "inherit_from: ../../.rubocop.yml\nCustom/DeferredCheck:\n  Severity: error\n")
      create_file('lib/sub/warn.rb', "x = 'a'\n")
      _passed, _runner, data = json_report(%w[lib], cache: 'false')

      expect(data['files'].first['offenses'].map { |o| o['severity'] }).to eq(['error'])
    end

    it 'supports file-global deferred checks when defer_investigation is passed nil' do
      stub_cop_class('Custom::DeferredCheck') do
        def on_new_investigation
          defer_investigation(data: processed_source.raw_source)
        end

        def investigate_deferred(records)
          records.each { |r| add_deferred_offense(r, message: 'Global deferred notice.') }
        end
      end
      create_file('lib/a.rb', "puts 1\n")
      _passed, _runner, data = json_report(%w[lib], cache: 'false')

      expect(data['files'].first['offenses'].map { |o| [o['location']['line'], o['message']] })
        .to eq([[1, 'Custom/DeferredCheck: Global deferred notice.']])
    end

    it 'autocorrects deferred offenses on disk when --autocorrect is enabled' do
      stub_cop_class('Custom::DeferredCheck') do
        extend RuboCop::Cop::AutoCorrector

        def on_str(node)
          defer_investigation(node, data: node.value) if node.value == 'legacy'
        end

        def investigate_deferred(records)
          records.each do |record|
            add_deferred_offense(record, message: 'Replace legacy.') do |corrector, range|
              corrector.replace(range, "'modern'")
            end
          end
        end
      end
      create_file('lib/fixme.rb', "x = 'legacy'\n")
      run_runner(%w[lib/fixme.rb], cache: 'false', autocorrect: true)

      expect(File.read('lib/fixme.rb')).to eq("x = 'modern'\n")
    end

    it 'autocorrects deferred offenses and honors --diff without modifying files on disk' do
      stub_cop_class('Custom::DeferredCheck') do
        extend RuboCop::Cop::AutoCorrector

        def on_str(node)
          defer_investigation(node, data: node.value) if node.value == 'legacy'
        end

        def investigate_deferred(records)
          records.each do |record|
            add_deferred_offense(record, message: 'Replace legacy.') do |corrector, range|
              corrector.replace(range, "'modern'")
            end
          end
        end
      end
      create_file('lib/fixme.rb', "x = 'legacy'\n")
      passed, runner = run_runner(%w[lib/fixme.rb], cache: 'false', autocorrect: true, diff: true)

      expect([passed, File.read('lib/fixme.rb'), runner.diffs.join])
        .to match([true, "x = 'legacy'\n", include("-x = 'legacy'\n+x = 'modern'")])
    end

    it 'respects --fail-fast during Phase 1 and Phase 2' do
      calls = batch_calls
      stub_cop_class('Custom::DeferredCheck') do
        define_method(:on_str) { |node| defer_investigation(node, data: node.value) }
        define_method(:investigate_deferred) do |records|
          calls << records
          records.each { |r| add_deferred_offense(r, message: 'Deferred fail.') }
        end
      end
      create_file('lib/one.rb', "a = 'x'\n")
      create_file('lib/two.rb', "b = 'y'\n")
      passed, _runner, data = json_report(%w[lib], cache: 'false', fail_fast: true)

      expect([passed, data['files'].size]).to eq([false, 1])
    end

    it 'bypasses stale per-file ResultCache entries so cross-file changes re-evaluate' do
      stub_cop_class('Custom::DeferredCheck') do
        def on_def(node)
          defer_investigation(node, data: { kind: :def, name: node.method_name })
        end

        def on_send(node)
          defer_investigation(node, data: { kind: :call, name: node.method_name })
        end

        def investigate_deferred(records)
          called = records.select { |r| r.data[:kind] == :call }.map { |r| r.data[:name] }
          records.select { |r| r.data[:kind] == :def }.each do |defn|
            add_deferred_offense(defn, message: 'Unused.') unless called.include?(defn.data[:name])
          end
        end
      end
      create_file('lib/defs.rb', "def target_fn; end\n")
      create_file('lib/calls.rb', "puts 1\n")
      first_pass = run_runner(%w[lib], cache: 'true').first
      File.write('lib/calls.rb', "target_fn\n")

      expect([first_pass, run_runner(%w[lib], cache: 'true').first]).to eq([false, true])
    end

    it 'raises an error when add_deferred_offense is called outside investigate_deferred' do
      cop_class = stub_cop_class('Custom::DeferredCheck') do
        def investigate_deferred(_records); end
      end

      expect { cop_class.new.add_deferred_offense({}, message: 'nope') }
        .to raise_error(RuboCop::Error, /investigate_deferred/)
    end

    it 'records Phase 2 cop exceptions into runner.errors cleanly' do
      stub_cop_class('Custom::DeferredCheck') do
        def on_str(node)
          defer_investigation(node, data: node.value)
        end

        def investigate_deferred(_records)
          raise 'batch explosion'
        end
      end
      create_file('lib/a.rb', "x = 'boom'\n")
      passed, runner = run_runner(%w[lib], cache: 'false')

      expect([passed, runner.errors.first]).to match([false, be_a(RuboCop::ErrorWithAnalyzedFileLocation)])
    end

    it 'does not run investigate_deferred or bypass ResultCache when the deferred cop is disabled' do
      calls = batch_calls
      stub_cop_class('Custom::DeferredCheck') do
        define_method(:on_str) { |node| defer_investigation(node, data: node.value) }
        define_method(:investigate_deferred) { |records| calls << records }
      end
      create_sample_config("Custom/DeferredCheck:\n  Enabled: false\n")
      create_file('lib/a.rb', "x = 'ok'\n")

      passed, runner = run_runner(%w[lib], cache: 'true')

      expect([passed, calls, runner.send(:cached_run?)]).to eq([true, [], true])
    end
  end
end
