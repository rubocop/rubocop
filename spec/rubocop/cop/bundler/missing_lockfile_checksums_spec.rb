# frozen_string_literal: true

RSpec.describe RuboCop::Cop::Bundler::MissingLockfileChecksums, :config, :isolated_environment do
  include FileHelper

  it 'registers an offense when `Gemfile.lock` written by Bundler 4 has no `CHECKSUMS` section' do
    create_file('Gemfile.lock', <<~LOCKFILE)
      BUNDLED WITH
        4.0.0
    LOCKFILE

    expect_offense(<<~RUBY, 'Gemfile')
      gem 'foo'
      ^{} `Gemfile.lock` has no `CHECKSUMS` section. Run `bundle lock --add-checksums` to add it.
    RUBY

    expect_no_corrections
  end

  it 'registers an offense when `gems.locked` written by Bundler 4 has no `CHECKSUMS` section' do
    create_file('gems.locked', <<~LOCKFILE)
      BUNDLED WITH
        4.0.0
    LOCKFILE

    expect_offense(<<~RUBY, 'gems.rb')
      gem 'foo'
      ^{} `gems.locked` has no `CHECKSUMS` section. Run `bundle lock --add-checksums` to add it.
    RUBY

    expect_no_corrections
  end

  it 'registers an offense when the lockfile is written by Bundler 2.6.0' do
    create_file('Gemfile.lock', <<~LOCKFILE)
      BUNDLED WITH
        2.6.0
    LOCKFILE

    expect_offense(<<~RUBY, 'Gemfile')
      gem 'foo'
      ^{} `Gemfile.lock` has no `CHECKSUMS` section. Run `bundle lock --add-checksums` to add it.
    RUBY

    expect_no_corrections
  end

  it 'registers an offense when the lockfile is written by a prerelease of Bundler 4' do
    create_file('Gemfile.lock', <<~LOCKFILE)
      BUNDLED WITH
        4.0.0.beta1
    LOCKFILE

    expect_offense(<<~RUBY, 'Gemfile')
      gem 'foo'
      ^{} `Gemfile.lock` has no `CHECKSUMS` section. Run `bundle lock --add-checksums` to add it.
    RUBY

    expect_no_corrections
  end

  it 'registers an offense when the lockfile is written by Bundler with a two-digit major version' do
    create_file('Gemfile.lock', <<~LOCKFILE)
      BUNDLED WITH
        10.0.0
    LOCKFILE

    expect_offense(<<~RUBY, 'Gemfile')
      gem 'foo'
      ^{} `Gemfile.lock` has no `CHECKSUMS` section. Run `bundle lock --add-checksums` to add it.
    RUBY

    expect_no_corrections
  end

  it 'registers an offense when the lockfile with CRLF line endings has no `CHECKSUMS` section' do
    create_file('Gemfile.lock', "BUNDLED WITH\r\n  4.0.0\r\n", retain_line_terminators: true)

    expect_offense(<<~RUBY, 'Gemfile')
      gem 'foo'
      ^{} `Gemfile.lock` has no `CHECKSUMS` section. Run `bundle lock --add-checksums` to add it.
    RUBY

    expect_no_corrections
  end

  it 'does not register an offense when the lockfile has a `CHECKSUMS` section' do
    create_file('Gemfile.lock', <<~LOCKFILE)
      CHECKSUMS
        foo (1.0.0) sha256=0123456789abcdef

      BUNDLED WITH
        4.0.0
    LOCKFILE

    expect_no_offenses(<<~RUBY, 'Gemfile')
      gem 'foo'
    RUBY
  end

  it 'does not register an offense when the lockfile with CRLF line endings has a `CHECKSUMS` section' do
    create_file(
      'Gemfile.lock', "CHECKSUMS\r\n\r\nBUNDLED WITH\r\n  4.0.0\r\n", retain_line_terminators: true
    )

    expect_no_offenses(<<~RUBY, 'Gemfile')
      gem 'foo'
    RUBY
  end

  it 'does not register an offense when the lockfile is written by Bundler 2.5' do
    create_file('Gemfile.lock', <<~LOCKFILE)
      BUNDLED WITH
        2.5.23
    LOCKFILE

    expect_no_offenses(<<~RUBY, 'Gemfile')
      gem 'foo'
    RUBY
  end

  it 'does not register an offense when the `BUNDLED WITH` section has a malformed version' do
    create_file('Gemfile.lock', <<~LOCKFILE)
      BUNDLED WITH
        foo
    LOCKFILE

    expect_no_offenses(<<~RUBY, 'Gemfile')
      gem 'foo'
    RUBY
  end

  it 'does not register an offense when the lockfile has no `BUNDLED WITH` section' do
    create_file('Gemfile.lock', <<~LOCKFILE)
      DEPENDENCIES
        foo
    LOCKFILE

    expect_no_offenses(<<~RUBY, 'Gemfile')
      gem 'foo'
    RUBY
  end

  it 'does not register an offense when the `BUNDLED WITH` section has no version' do
    create_file('Gemfile.lock', <<~LOCKFILE)
      BUNDLED WITH
    LOCKFILE

    expect_no_offenses(<<~RUBY, 'Gemfile')
      gem 'foo'
    RUBY
  end

  it 'does not register an offense when the lockfile does not exist' do
    expect_no_offenses(<<~RUBY, 'Gemfile')
      gem 'foo'
    RUBY
  end

  it 'does not register an offense when the lockfile cannot be read' do
    Dir.mkdir('Gemfile.lock')

    expect_no_offenses(<<~RUBY, 'Gemfile')
      gem 'foo'
    RUBY
  end

  it 'does not register an offense for a nested `Gemfile` when the resolved lockfile is not next to it' do
    create_file('Gemfile.lock', <<~LOCKFILE)
      BUNDLED WITH
        4.0.0
    LOCKFILE

    expect_no_offenses(<<~RUBY, 'nested/Gemfile')
      gem 'foo'
    RUBY
  end

  it 'does not register an offense for `gems.rb` when a `Gemfile.lock` is resolved instead of `gems.locked`' do
    create_file('Gemfile.lock', <<~LOCKFILE)
      CHECKSUMS
        foo (1.0.0) sha256=0123456789abcdef

      BUNDLED WITH
        4.0.0
    LOCKFILE
    create_file('gems.locked', <<~LOCKFILE)
      BUNDLED WITH
        4.0.0
    LOCKFILE

    expect_no_offenses(<<~RUBY, 'gems.rb')
      gem 'foo'
    RUBY
  end

  describe '#external_dependency_checksum' do
    it 'returns the lockfile path when the lockfile has no `CHECKSUMS` section' do
      lockfile_path = create_file('Gemfile.lock', <<~LOCKFILE)
        BUNDLED WITH
          4.0.0
      LOCKFILE

      expect(cop.external_dependency_checksum).to eq(lockfile_path)
    end

    it 'returns nil when the lockfile has a `CHECKSUMS` section' do
      create_file('Gemfile.lock', <<~LOCKFILE)
        CHECKSUMS
          foo (1.0.0) sha256=0123456789abcdef

        BUNDLED WITH
          4.0.0
      LOCKFILE

      expect(cop.external_dependency_checksum).to be_nil
    end

    it 'returns nil when the lockfile does not exist' do
      expect(cop.external_dependency_checksum).to be_nil
    end
  end

  context 'when the result cache is enabled' do
    let(:options) do
      {
        cache: 'true',
        only: ['Bundler/MissingLockfileChecksums'],
        formatters: [['progress', 'formatter_output.txt']]
      }
    end

    it 'does not replay the cached offense after `CHECKSUMS` is added to the lockfile' do
      create_file('Gemfile', "gem 'foo'")
      create_file('Gemfile.lock', <<~LOCKFILE)
        BUNDLED WITH
          4.0.0
      LOCKFILE

      expect(RuboCop::Runner.new(options, RuboCop::ConfigStore.new).run(['Gemfile'])).to be(false)

      create_file('Gemfile.lock', <<~LOCKFILE)
        CHECKSUMS
          foo (1.0.0) sha256=0123456789abcdef

        BUNDLED WITH
          4.0.0
      LOCKFILE

      # `Gemfile` is unchanged, so only `external_dependency_checksum` can invalidate its cache.
      expect(RuboCop::Runner.new(options, RuboCop::ConfigStore.new).run(['Gemfile'])).to be(true)
    end

    it 'does not replay the cached result without offenses after `CHECKSUMS` is removed from the lockfile' do
      create_file('Gemfile', "gem 'foo'")
      create_file('Gemfile.lock', <<~LOCKFILE)
        CHECKSUMS
          foo (1.0.0) sha256=0123456789abcdef

        BUNDLED WITH
          4.0.0
      LOCKFILE

      expect(RuboCop::Runner.new(options, RuboCop::ConfigStore.new).run(['Gemfile'])).to be(true)

      create_file('Gemfile.lock', <<~LOCKFILE)
        BUNDLED WITH
          4.0.0
      LOCKFILE

      expect(RuboCop::Runner.new(options, RuboCop::ConfigStore.new).run(['Gemfile'])).to be(false)
    end
  end
end
