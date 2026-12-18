# frozen_string_literal: true

RSpec.describe RuboCop::Formatter::AgentFormatter do
  subject(:formatter) { described_class.new(output, options) }

  let(:output) { StringIO.new }
  let(:options) { {} }
  let(:file) { File.expand_path('lib/example.rb') }
  let(:location) do
    source_buffer = Parser::Source::Buffer.new('test', 1)
    source_buffer.source = "a\nbcd\n"
    Parser::Source::Range.new(source_buffer, 3, 4)
  end

  def offense(status, message: 'Lint/Example: This is a message.', severity: :warning, **options)
    RuboCop::Cop::Offense.new(severity, location, message, 'Lint/Example', status, **options)
  end

  def report(*offenses)
    formatter.started([file])
    formatter.file_finished(file, offenses)
    formatter.finished([file])
    output.string
  end

  it 'prints one line per offense with a relative path and the severity name' do
    offenses = [offense(:unsupported), offense(:unsupported, severity: :convention)]

    expect(report(*offenses)).to eq(<<~OUTPUT)
      lib/example.rb:2:2: warning: Lint/Example: This is a message.
      lib/example.rb:2:2: convention: Lint/Example: This is a message.
      1 file inspected, 2 offenses detected
    OUTPUT
  end

  it 'marks an offense that safe autocorrection fixes' do
    expect(report(offense(:uncorrected)))
      .to include("Lint/Example: This is a message. [correctable]\n")
  end

  it 'marks an offense that only unsafe autocorrection fixes' do
    expect(report(offense(:uncorrected, correction_safe: false)))
      .to include("Lint/Example: This is a message. [correctable with -A]\n")
  end

  context 'when safe autocorrection has run' do
    let(:options) { { autocorrect: true, safe_autocorrect: true } }

    it 'marks only what the unsafe corrections would fix' do
      output = report(offense(:uncorrected), offense(:uncorrected, correction_safe: false))

      expect(output).to start_with(<<~OUTPUT)
        lib/example.rb:2:2: warning: Lint/Example: This is a message.
        lib/example.rb:2:2: warning: Lint/Example: This is a message. [correctable with -A]
      OUTPUT
    end
  end

  context 'when all of autocorrection has run' do
    let(:options) { { autocorrect: true } }

    it 'marks nothing as correctable' do
      output = report(offense(:uncorrected), offense(:uncorrected, correction_safe: false))

      expect(output).not_to include('[correctable')
    end
  end

  it 'leaves out corrected offenses but counts them in the summary' do
    expect(report(offense(:corrected), offense(:unsupported))).to eq(<<~OUTPUT)
      lib/example.rb:2:2: warning: Lint/Example: This is a message.
      1 file inspected, 2 offenses detected, 1 offense corrected
    OUTPUT
  end

  it 'keeps an offense that was hidden behind a todo comment' do
    expect(report(offense(:corrected_with_todo)))
      .to include("Lint/Example: This is a message. [todo]\n")
  end

  it 'marks a suppressed offense' do
    expect(report(offense(:disabled))).to include("Lint/Example: This is a message. [suppressed]\n")
  end

  it 'adds the cop name when the message comes without it' do
    expect(report(offense(:unsupported, message: 'This is a message.')))
      .to include("warning: Lint/Example: This is a message.\n")
  end

  it 'puts a multiline message on one line' do
    expect(report(offense(:unsupported, message: "Lint/Example: unexpected\ntoken")))
      .to include("warning: Lint/Example: unexpected token\n")
  end

  it 'reports a run without offenses in one line' do
    formatter.started([file])
    formatter.finished([file])

    expect(output.string).to eq("1 file inspected, no offenses detected\n")
  end

  context 'when color is forced' do
    let(:options) { { color: true } }

    it 'still prints no escape sequences' do
      expect(report(offense(:uncorrected))).not_to include("\e")
    end
  end
end
