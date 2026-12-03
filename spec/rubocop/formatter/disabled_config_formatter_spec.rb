# frozen_string_literal: true

RSpec.describe RuboCop::Formatter::DisabledConfigFormatter, :isolated_environment,
               :restore_registry do
  include FileHelper

  subject(:formatter) { described_class.new(output) }

  include_context 'mock console output'

  let(:output) do
    io = StringIO.new

    def io.path
      '.rubocop_todo.yml'
    end

    io
  end

  let(:offenses) do
    [RuboCop::Cop::Offense.new(:convention, location, 'message', 'Test/Cop1'),
     RuboCop::Cop::Offense.new(:convention, location, 'message', 'Test/Cop2')]
  end

  let(:location) { FakeLocation.new(line: 1, column: 5) }

  let(:heading) do
    format(
      described_class::HEADING,
      command: expected_heading_command,
      timestamp: expected_heading_timestamp
    )
  end

  let(:expected_heading_command) { 'rubocop --auto-gen-config' }

  let(:expected_heading_timestamp) { "on #{Time.now} " }
  let(:config_store) { instance_double(RuboCop::ConfigStore) }
  let(:pwd_config) { instance_double(RuboCop::Config) }
  let(:options) { { config_store: config_store } }

  before do
    stub_cop_class('Test::Cop1')
    stub_cop_class('Test::Cop2')
    # Avoid intermittent failure when another test set ConfigLoader options
    RuboCop::ConfigLoader.clear_options

    allow(Time).to receive(:now).and_return(Time.now)
    allow(config_store).to receive(:for_pwd).and_return(pwd_config)
    allow(pwd_config).to receive(:[]).and_return(nil)
  end

  context 'when any offenses are detected' do
    before do
      formatter.started(['test_a.rb', 'test_b.rb'])
      formatter.file_started('test_a.rb', options)
      formatter.file_finished('test_a.rb', offenses)
      formatter.file_started('test_b.rb', options)
      formatter.file_finished('test_b.rb', [offenses.first])
      formatter.finished(['test_a.rb', 'test_b.rb'])
    end

    let(:expected_rubocop_todo) do
      [heading,
       '# Offense count: 2',
       'Test/Cop1:',
       '  Exclude:',
       "    - 'test_a.rb'",
       "    - 'test_b.rb'",
       '',
       '# Offense count: 1',
       'Test/Cop2:',
       '  Exclude:',
       "    - 'test_a.rb'",
       ''].join("\n")
    end

    it 'displays YAML configuration disabling all cops with offenses' do
      expect(output.string).to eq(expected_rubocop_todo)
      expect($stdout.string).to eq("Created .rubocop_todo.yml.\n")
    end
  end

  context "when there's .rubocop.yml" do
    before do
      create_file('.rubocop.yml', <<~'YAML')
        Test/Cop1:
          Exclude:
            - Gemfile
        Test/Cop2:
          Exclude:
            - "**/*.blah"
            - !ruby/regexp /.*/bar/*/foo\.rb$/
      YAML

      formatter.started(['test_a.rb', 'test_b.rb'])
      formatter.file_started('test_a.rb', options)
      formatter.file_finished('test_a.rb', offenses)
      formatter.file_started('test_b.rb', options)
      formatter.file_finished('test_b.rb', [offenses.first])

      allow(RuboCop::ConfigLoader.default_configuration).to receive(:[]).and_return({})
      formatter.finished(['test_a.rb', 'test_b.rb'])
    end

    let(:expected_rubocop_todo) do
      [heading,
       '# Offense count: 2',
       'Test/Cop1:',
       '  Exclude:',
       "    - 'Gemfile'",
       "    - 'test_a.rb'",
       "    - 'test_b.rb'",
       '',
       '# Offense count: 1',
       'Test/Cop2:',
       '  Exclude:',
       "    - '**/*.blah'",
       '    - !ruby/regexp /.*/bar/*/foo\.rb$/',
       "    - 'test_a.rb'",
       ''].join("\n")
    end

    it 'merges in excludes from .rubocop.yml' do
      expect(output.string).to eq(expected_rubocop_todo)
    end
  end

  context 'when exclude_limit option is omitted' do
    before do
      formatter.started(filenames)

      filenames.each do |filename|
        formatter.file_started(filename, options)

        if filename == filenames.last
          formatter.file_finished(filename, [offenses.first])
        else
          formatter.file_finished(filename, offenses)
        end
      end

      formatter.finished(filenames)
    end

    let(:filenames) { Array.new(16) { |index| format('test_%02d.rb', index + 1) } }

    let(:expected_rubocop_todo) do
      [heading,
       '# Offense count: 16',
       'Test/Cop1:',
       '  Enabled: false',
       '',
       '# Offense count: 15',
       'Test/Cop2:',
       '  Exclude:',
       "    - 'test_01.rb'",
       "    - 'test_02.rb'",
       "    - 'test_03.rb'",
       "    - 'test_04.rb'",
       "    - 'test_05.rb'",
       "    - 'test_06.rb'",
       "    - 'test_07.rb'",
       "    - 'test_08.rb'",
       "    - 'test_09.rb'",
       "    - 'test_10.rb'",
       "    - 'test_11.rb'",
       "    - 'test_12.rb'",
       "    - 'test_13.rb'",
       "    - 'test_14.rb'",
       "    - 'test_15.rb'",
       ''].join("\n")
    end

    it 'disables the cop with 15 offending files' do
      expect(output.string).to eq(expected_rubocop_todo)
    end
  end

  context 'when exclude_limit option is passed' do
    before do
      formatter.started(filenames)

      filenames.each do |filename|
        formatter.file_started(filename, options)

        if filename == filenames.last
          formatter.file_finished(filename, [offenses.first])
        else
          formatter.file_finished(filename, offenses)
        end
      end

      formatter.finished(filenames)
    end

    let(:formatter) { described_class.new(output, exclude_limit: 5) }

    let(:filenames) { Array.new(6) { |index| format('test_%02d.rb', index + 1) } }

    let(:expected_heading_command) { 'rubocop --auto-gen-config --exclude-limit 5' }

    let(:expected_rubocop_todo) do
      [heading,
       '# Offense count: 6',
       'Test/Cop1:',
       '  Enabled: false',
       '',
       '# Offense count: 5',
       'Test/Cop2:',
       '  Exclude:',
       "    - 'test_01.rb'",
       "    - 'test_02.rb'",
       "    - 'test_03.rb'",
       "    - 'test_04.rb'",
       "    - 'test_05.rb'",
       ''].join("\n")
    end

    it 'respects the file exclusion list limit' do
      expect(output.string).to eq(expected_rubocop_todo)
    end
  end

  context 'when disable_pending_cops option is passed' do
    before do
      formatter.started([])
      formatter.finished([])
    end

    let(:formatter) { described_class.new(output, disable_pending_cops: true) }

    let(:expected_heading_command) { 'rubocop --auto-gen-config --disable-pending-cops' }

    it 'includes the option in the generation command' do
      expect(output.string).to eq(heading)
    end
  end

  context 'when enable_pending_cops option is passed' do
    before do
      formatter.started([])
      formatter.finished([])
    end

    let(:formatter) { described_class.new(output, enable_pending_cops: true) }

    let(:expected_heading_command) { 'rubocop --auto-gen-config --enable-pending-cops' }

    it 'includes the option in the generation command' do
      expect(output.string).to eq(heading)
    end
  end

  context 'when no files are inspected' do
    before do
      formatter.started([])
      formatter.finished([])
    end

    it 'creates a .rubocop_todo.yml even in such case' do
      expect(output.string).to eq(heading)
    end
  end

  context 'when a cop has a frozen array config parameter' do
    before do
      default_config = RuboCop::ConfigLoader.default_configuration
      allow(default_config).to receive(:[]).with('Test/Cop1').and_return(
        {
          'Enabled' => true,
          'AllowedOperators' => %w[* + & | ^].freeze
        }
      )
      allow(default_config).to receive(:[]).with('Test/Cop2').and_return({})

      formatter.started(['test_a.rb'])
      formatter.file_started('test_a.rb', options)
      formatter.file_finished('test_a.rb', offenses)
      formatter.finished(['test_a.rb'])
    end

    it 'does not raise a `FrozenError`' do
      expect(output.string).to include('# AllowedOperators: *, +, &, |, ^')
    end
  end

  context 'with autocorrect supported cop', :restore_registry do
    before do
      stub_cop_class('Test::Cop3') { extend RuboCop::Cop::AutoCorrector }

      formatter.started(['test_autocorrect.rb'])
      formatter.file_started('test_autocorrect.rb', options)
      formatter.file_finished('test_autocorrect.rb', offenses)
      formatter.finished(['test_autocorrect.rb'])
    end

    let(:expected_rubocop_todo) do
      [heading,
       '# Offense count: 1',
       '# This cop supports safe autocorrection (--autocorrect).',
       'Test/Cop3:',
       '  Exclude:',
       "    - 'test_autocorrect.rb'",
       ''].join("\n")
    end

    let(:offenses) do
      [
        RuboCop::Cop::Offense.new(:convention, location, 'message', 'Test/Cop3')
      ]
    end

    it 'adds a comment about --autocorrect option' do
      expect(output.string).to eq(expected_rubocop_todo)
    end
  end

  context 'with local custom cop autocorrect settings', :restore_registry do
    let(:cop_name) { 'Custom/TestCop' }
    let(:offenses) do
      [RuboCop::Cop::Offense.new(:convention, location, 'message', cop_name)]
    end
    let(:expected_rubocop_todo) do
      [heading,
       '# Offense count: 1',
       '# This cop supports unsafe autocorrection (--autocorrect-all).',
       "#{cop_name}:",
       '  Exclude:',
       "    - 'test_autocorrect.rb'",
       ''].join("\n")
    end

    before do
      stub_cop_class('Custom::TestCop') { extend RuboCop::Cop::AutoCorrector }

      allow(pwd_config).to receive(:[]).with(cop_name).and_return({ 'SafeAutoCorrect' => false })
      allow(RuboCop::ConfigLoader.default_configuration)
        .to receive(:[])
        .with(cop_name)
        .and_return(nil)

      formatter.started(['test_autocorrect.rb'])
      formatter.file_started('test_autocorrect.rb', options)
      formatter.file_finished('test_autocorrect.rb', offenses)
      formatter.finished(['test_autocorrect.rb'])
    end

    it 'uses project config when default config is unavailable' do
      expect(output.string).to eq(expected_rubocop_todo)
    end
  end

  context 'when cops detected configuration while inspecting' do
    let(:filenames) { %w[test_a.rb test_b.rb test_c.rb] }
    let(:default_config) { RuboCop::ConfigLoader.default_configuration }
    let(:files_list) { ["    - 'test_a.rb'", "    - 'test_b.rb'", "    - 'test_c.rb'"] }
    let(:todo) do
      formatter.started(filenames)
      filenames.each do |filename|
        formatter.file_started(filename, options)
        formatter.file_finished(filename, offenses)
      end
      formatter.finished(filenames)
      output.string
    end

    before do
      allow(default_config).to receive(:[]).with('Test/Cop1').and_return(
        { 'Enabled' => true, 'AllowFoo' => true, 'EnforcedStyle' => 'foo',
          'SupportedStyles' => %w[foo bar], 'Max' => 10 }
      )
      allow(default_config).to receive(:[]).with('Test/Cop2').and_return(
        { 'Enabled' => true, 'MinSize' => 2 }
      )
      allow(pwd_config).to receive(:for_cop).with('Test/Cop1').and_return({ 'Max' => 10 })

      described_class.config_to_allow_offenses = {
        'Test/Cop1' => { 'EnforcedStyle' => 'bar' },
        'Test/Cop2' => { 'EnforcedStyle' => 'percent', 'MinSize' => 3 }
      }
      described_class.detected_styles = { 'Test/Cop1' => ['bar'] }
    end

    after do
      described_class.config_to_allow_offenses = {}
      described_class.detected_styles = {}
    end

    it 'writes the detected configuration' do
      expect(todo).to eq(
        [heading,
         '# Offense count: 3',
         '# Configuration parameters: AllowFoo, Max.',
         '# SupportedStyles: foo, bar',
         'Test/Cop1:',
         '  EnforcedStyle: bar',
         '',
         '# Offense count: 3',
         'Test/Cop2:',
         '  EnforcedStyle: percent',
         '  MinSize: 3',
         ''].join("\n")
      )
    end

    context 'when auto_gen_only_exclude option is passed' do
      let(:formatter) { described_class.new(output, auto_gen_only_exclude: true) }

      let(:expected_heading_command) { 'rubocop --auto-gen-config --auto-gen-only-exclude' }

      it 'ignores the detected configuration and excludes the offending files' do
        expect(todo).to eq(
          [heading,
           '# Offense count: 3',
           '# Configuration parameters: AllowFoo, EnforcedStyle, Max.',
           '# SupportedStyles: foo, bar',
           'Test/Cop1:',
           '  Exclude:',
           *files_list,
           '',
           '# Offense count: 3',
           '# Configuration parameters: MinSize.',
           'Test/Cop2:',
           '  Exclude:',
           *files_list,
           ''].join("\n")
        )
      end
    end

    context 'when auto_gen_only_exclude option is passed and the exclude limit is exceeded' do
      include_context 'with exclude limit tracking'

      let(:formatter) do
        described_class.new(output, auto_gen_only_exclude: true, exclude_limit: 2)
      end

      let(:expected_heading_command) do
        'rubocop --auto-gen-config --auto-gen-only-exclude --exclude-limit 2'
      end

      before do
        cop_dir = RuboCop::ExcludeLimit.cop_dir_for('Test/Cop1')
        cop_dir.mkpath
        cop_dir.join('Max').write("12\n15\n")
      end

      it 'sets `Max` from the exclude limit files and disables cops without one' do
        expect(todo).to eq(
          [heading,
           '# Offense count: 3',
           '# Configuration parameters: AllowFoo, EnforcedStyle.',
           '# SupportedStyles: foo, bar',
           'Test/Cop1:',
           '  Max: 15',
           '',
           '# Offense count: 3',
           '# Configuration parameters: MinSize.',
           'Test/Cop2:',
           '  Enabled: false',
           ''].join("\n")
        )
      end
    end
  end
end
