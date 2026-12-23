# frozen_string_literal: true

RSpec.describe 'RuboCop::CLI --changed-lines', :isolated_environment do # rubocop:disable RSpec/DescribeClass
  subject(:cli) { RuboCop::CLI.new }

  include_context 'cli spec behavior'

  def git(*args)
    _stdout, stderr, status = Open3.capture3('git', *args)

    raise "git #{args.join(' ')} failed: #{stderr}" unless status.success?
  end

  def git_init
    git('init')
    # `git commit` may spawn a detached background maintenance process whose own lock file removal
    # races with the temporary directory cleanup and makes it raise `Errno::ENOENT`.
    git('config', 'maintenance.auto', 'false')
    git('config', 'gc.auto', '0')
  end

  def commit_all(message)
    git('add', '-A')
    git('-c', 'user.email=test@example.com', '-c', 'user.name=Test', 'commit', '-m', message)
  end

  def offenses
    $stdout.string.lines.grep(/:\d+:\d+: /).map do |line|
      line.sub("#{Dir.pwd}/", '')[%r{\A\S+:\d+:\d+: \w: (?:\[\w+\] )?[\w/]+}]
    end
  end

  let(:legacy_source) do
    <<~RUBY
      # frozen_string_literal: true

      def legacy
        puts "old"
      end
    RUBY
  end

  before do
    git_init
    create_file('.rubocop.yml', <<~YAML)
      AllCops:
        NewCops: disable
        SuggestExtensions: false
    YAML
    create_file('lib/legacy.rb', legacy_source)
    commit_all('init')
  end

  it 'reports only the offenses on the lines that differ from HEAD' do
    create_file('lib/legacy.rb', "#{legacy_source}\ndef added\n  puts \"new\"\nend\n")

    expect(cli.run(['--changed-lines', '--format', 'emacs'])).to eq(1)
    expect(offenses).to eq(['lib/legacy.rb:8:8: C: [Correctable] Style/StringLiterals'])
  end

  it 'passes when the changed lines have no offenses' do
    create_file('lib/legacy.rb', "#{legacy_source}\ndef added\n  puts 'new'\nend\n")

    expect(cli.run(['--changed-lines', '--format', 'emacs'])).to eq(0)
    expect(offenses).to be_empty
  end

  it 'reports every offense of a file the revision does not have' do
    create_file('lib/added.rb', "puts \"new\"\n")

    expect(cli.run(['--changed-lines', '--format', 'emacs'])).to eq(1)
    expect(offenses).to eq(
      ['lib/added.rb:1:1: C: [Correctable] Style/FrozenStringLiteralComment',
       'lib/added.rb:1:6: C: [Correctable] Style/StringLiterals']
    )
  end

  it 'compares against the revision given to `--changed`' do
    create_file('lib/legacy.rb', "#{legacy_source}\ndef added\n  puts \"new\"\nend\n")
    commit_all('second')

    expect(cli.run(['--changed=HEAD~1', '--changed-lines', '--format', 'emacs'])).to eq(1)
    expect(offenses).to eq(['lib/legacy.rb:8:8: C: [Correctable] Style/StringLiterals'])
  end

  it 'reports an offense that spans a changed line' do
    create_file('.rubocop.yml', <<~YAML)
      AllCops:
        NewCops: disable
        SuggestExtensions: false
      Metrics/MethodLength:
        Max: 2
    YAML
    commit_all('config')
    create_file('lib/legacy.rb',
                legacy_source.sub("  puts \"old\"\n", "  puts \"old\"\n  foo\n  bar\n"))

    expect(cli.run(['--changed-lines', '--format', 'emacs'])).to eq(1)
    expect(offenses).to eq(['lib/legacy.rb:3:1: R: Metrics/MethodLength'])
  end

  it 'corrects only the offenses on the changed lines' do
    create_file('lib/legacy.rb', "#{legacy_source}\ndef added\n  puts \"new\"\nend\n")

    expect(cli.run(['--changed-lines', '-a', '--format', 'emacs'])).to eq(0)
    expect(File.read('lib/legacy.rb')).to eq("#{legacy_source}\ndef added\n  puts 'new'\nend\n")
  end

  it 'leaves out an offense about the file as a whole' do
    create_file('lib/Legacy-File.rb', legacy_source)
    commit_all('badly named')
    create_file('lib/Legacy-File.rb', "#{legacy_source}\nfoo\n")

    expect(cli.run(['--changed-lines', '--format', 'emacs'])).to eq(0)
    expect(offenses).to be_empty
  end

  it 'does not take the lines a correction rewrote for changed ones' do
    create_file('lib/legacy.rb', <<~RUBY)
      # frozen_string_literal: true

      def legacy
            puts "one"
            puts "two"
      end
    RUBY
    commit_all('misindented')
    create_file('lib/legacy.rb', <<~RUBY)
      # frozen_string_literal: true

      def legacy
            puts 'changed'
            puts "two"
      end
    RUBY

    expect(cli.run(['--changed-lines', '-a', '--format', 'emacs'])).to eq(0)
    expect(File.read('lib/legacy.rb')).to eq(<<~RUBY)
      # frozen_string_literal: true

      def legacy
        puts 'changed'
            puts "two"
      end
    RUBY
  end

  it 'reports a syntax error wherever it is' do
    create_file('lib/legacy.rb', legacy_source.sub('def legacy', 'def legacy('))

    expect(cli.run(['--changed-lines', '--format', 'emacs'])).to eq(1)
    expect($stdout.string).to include('Lint/Syntax')
  end

  it 'does not take a directive for an offense on an unchanged line as redundant' do
    create_file('lib/legacy.rb',
                legacy_source.sub('"old"', '"old" # rubocop:disable Style/StringLiterals'))
    commit_all('directive')
    create_file(
      'lib/legacy.rb',
      legacy_source.sub('"old"', "\"old\" # rubocop:disable Style/StringLiterals\n  foo # changed")
    )

    expect(cli.run(['--changed-lines', '--format', 'emacs'])).to eq(0)
    expect(offenses).to be_empty
  end

  it 'does not read or write the result cache' do
    create_file('lib/legacy.rb', "#{legacy_source}\ndef added\n  puts \"new\"\nend\n")

    expect(cli.run(['--changed-lines', '--cache', 'true', '--format', 'emacs'])).to eq(1)
    commit_all('second')
    $stdout.string = +''

    expect(cli.run(['--cache', 'true', '--format', 'emacs', 'lib'])).to eq(1)
    expect(offenses.size).to eq(2)
  end

  it 'rejects `--stdin`' do
    expect(cli.run(['--changed-lines', '--stdin', 'lib/legacy.rb'])).to eq(2)
    expect($stderr.string).to include('--changed-lines cannot be used with --stdin.')
  end

  it 'rejects `--auto-gen-config`' do
    expect(cli.run(['--changed-lines', '--auto-gen-config'])).to eq(2)
    expect($stderr.string).to include('--changed-lines cannot be used with --auto-gen-config.')
  end
end
