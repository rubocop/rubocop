# frozen_string_literal: true

RSpec.describe RuboCop::Cop::Style::RequireRelative, :config do
  it 'registers an offense when using `File.expand_path` with `__dir__`' do
    expect_offense(<<~RUBY)
      require File.expand_path('foo', __dir__)
      ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use `require_relative` to require a file relative to the current file.
    RUBY

    expect_correction(<<~RUBY)
      require_relative 'foo'
    RUBY
  end

  it 'registers an offense when using `File.expand_path` with a parent directory and `__dir__`' do
    expect_offense(<<~RUBY)
      require File.expand_path("../lib/foo", __dir__)
      ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use `require_relative` to require a file relative to the current file.
    RUBY

    expect_correction(<<~RUBY)
      require_relative "../lib/foo"
    RUBY
  end

  it 'registers an offense when using `::File.expand_path` with `File.dirname(__FILE__)`' do
    expect_offense(<<~RUBY)
      require ::File.expand_path('foo', File.dirname(__FILE__))
      ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use `require_relative` to require a file relative to the current file.
    RUBY

    expect_correction(<<~RUBY)
      require_relative 'foo'
    RUBY
  end

  it 'registers an offense when using parentheses' do
    expect_offense(<<~RUBY)
      require(File.expand_path('foo', __dir__))
      ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use `require_relative` to require a file relative to the current file.
    RUBY

    expect_correction(<<~RUBY)
      require_relative('foo')
    RUBY
  end

  it 'registers an offense when using `File.join` with `__dir__`' do
    expect_offense(<<~RUBY)
      require File.join(__dir__, 'lib', 'foo')
      ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use `require_relative` to require a file relative to the current file.
    RUBY

    expect_correction(<<~RUBY)
      require_relative 'lib/foo'
    RUBY
  end

  it 'registers an offense when using `File.join` with `File.dirname(__FILE__)` and a leading slash' do
    expect_offense(<<~RUBY)
      require File.join(File.dirname(__FILE__), '/foo')
      ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use `require_relative` to require a file relative to the current file.
    RUBY

    expect_correction(<<~RUBY)
      require_relative 'foo'
    RUBY
  end

  it 'registers an offense when concatenating `__dir__` and a path' do
    expect_offense(<<~RUBY)
      require __dir__ + '/foo'
      ^^^^^^^^^^^^^^^^^^^^^^^^ Use `require_relative` to require a file relative to the current file.
    RUBY

    expect_correction(<<~RUBY)
      require_relative 'foo'
    RUBY
  end

  it 'registers an offense when concatenating `File.dirname(__FILE__)` and a path' do
    expect_offense(<<~RUBY)
      require File.dirname(__FILE__) + '/lib/foo'
      ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use `require_relative` to require a file relative to the current file.
    RUBY

    expect_correction(<<~RUBY)
      require_relative 'lib/foo'
    RUBY
  end

  it 'registers an offense when interpolating `__dir__`' do
    expect_offense(<<~'RUBY')
      require "#{__dir__}/foo"
      ^^^^^^^^^^^^^^^^^^^^^^^^ Use `require_relative` to require a file relative to the current file.
    RUBY

    expect_correction(<<~RUBY)
      require_relative "foo"
    RUBY
  end

  it 'registers an offense when interpolating `File.dirname(__FILE__)` and another value' do
    expect_offense(<<~'RUBY')
      require "#{File.dirname(__FILE__)}/foo/#{name}"
      ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use `require_relative` to require a file relative to the current file.
    RUBY

    expect_correction(<<~'RUBY')
      require_relative "foo/#{name}"
    RUBY
  end

  it 'registers an offense when interpolating `__dir__` followed only by an interpolation' do
    expect_offense(<<~'RUBY')
      require "#{__dir__}/#{name}"
      ^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use `require_relative` to require a file relative to the current file.
    RUBY

    expect_correction(<<~'RUBY')
      require_relative "#{name}"
    RUBY
  end

  it 'does not register an offense when using `require_relative`' do
    expect_no_offenses(<<~RUBY)
      require_relative 'foo'
    RUBY
  end

  it 'does not register an offense when requiring a feature from the load path' do
    expect_no_offenses(<<~RUBY)
      require 'foo'
    RUBY
  end

  it 'does not register an offense when using `File.expand_path` with `__FILE__`' do
    expect_no_offenses(<<~RUBY)
      require File.expand_path('../foo', __FILE__)
    RUBY
  end

  it 'does not register an offense when using `File.expand_path` with a home directory path' do
    expect_no_offenses(<<~RUBY)
      require File.expand_path('~/foo', __dir__)
    RUBY
  end

  it 'does not register an offense when using `File.expand_path` with another directory' do
    expect_no_offenses(<<~RUBY)
      require File.expand_path('foo', root)
    RUBY
  end

  it 'does not register an offense when using `File.join` with a variable path' do
    expect_no_offenses(<<~RUBY)
      require File.join(__dir__, name)
    RUBY
  end

  it 'does not register an offense when interpolating another directory' do
    expect_no_offenses(<<~'RUBY')
      require "#{root}/foo"
    RUBY
  end

  it 'does not register an offense when interpolating `__dir__` without a separator' do
    expect_no_offenses(<<~'RUBY')
      require "#{__dir__}foo"
    RUBY
  end

  it 'does not register an offense when interpolating `__dir__` followed only by a separator' do
    expect_no_offenses(<<~'RUBY')
      require "#{__dir__}/"
    RUBY
  end

  it 'does not register an offense when using `File.expand_path` with an empty path' do
    expect_no_offenses(<<~RUBY)
      require File.expand_path('', __dir__)
    RUBY
  end

  it 'does not register an offense when interpolating `__dir__` in a heredoc' do
    expect_no_offenses(<<~'RUBY')
      require <<~PATH
        #{__dir__}/foo
      PATH
    RUBY
  end

  it 'registers an offense when interpolating `__dir__` in a percent literal' do
    expect_offense(<<~'RUBY')
      require %(#{__dir__}/foo)
      ^^^^^^^^^^^^^^^^^^^^^^^^^ Use `require_relative` to require a file relative to the current file.
    RUBY

    expect_correction(<<~RUBY)
      require_relative %(foo)
    RUBY
  end

  it 'does not register an offense when requiring `__dir__` itself' do
    expect_no_offenses(<<~RUBY)
      require __dir__
    RUBY
  end

  it 'does not register an offense when `require` has a receiver' do
    expect_no_offenses(<<~RUBY)
      Kernel.require File.expand_path('foo', __dir__)
    RUBY
  end
end
