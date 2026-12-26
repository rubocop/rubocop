# frozen_string_literal: true

RSpec.describe RuboCop::Cop::Lint::AbstractMethodError, :config do
  context 'when target ruby version >= 4.1', :ruby41 do
    it 'registers an offense when a method only raises `NotImplementedError`' do
      expect_offense(<<~RUBY)
        def do_something
          raise NotImplementedError
                ^^^^^^^^^^^^^^^^^^^ Use `AbstractMethodError` instead of `NotImplementedError` for abstract methods.
        end
      RUBY

      expect_correction(<<~RUBY)
        def do_something
          raise AbstractMethodError
        end
      RUBY
    end

    it 'registers an offense when a method only raises `::NotImplementedError`' do
      expect_offense(<<~RUBY)
        def do_something
          raise ::NotImplementedError
                ^^^^^^^^^^^^^^^^^^^^^ Use `AbstractMethodError` instead of `NotImplementedError` for abstract methods.
        end
      RUBY

      expect_correction(<<~RUBY)
        def do_something
          raise ::AbstractMethodError
        end
      RUBY
    end

    it 'registers an offense when raising `NotImplementedError` with a message' do
      expect_offense(<<~RUBY)
        def do_something(arg)
          raise NotImplementedError, "message"
                ^^^^^^^^^^^^^^^^^^^ Use `AbstractMethodError` instead of `NotImplementedError` for abstract methods.
        end
      RUBY

      expect_correction(<<~RUBY)
        def do_something(arg)
          raise AbstractMethodError, "message"
        end
      RUBY
    end

    it 'registers an offense when raising `NotImplementedError.new`' do
      expect_offense(<<~RUBY)
        def do_something
          raise NotImplementedError.new("message")
                ^^^^^^^^^^^^^^^^^^^ Use `AbstractMethodError` instead of `NotImplementedError` for abstract methods.
        end
      RUBY

      expect_correction(<<~RUBY)
        def do_something
          raise AbstractMethodError.new("message")
        end
      RUBY
    end

    it 'registers an offense when raising `NotImplementedError&.new`' do
      expect_offense(<<~RUBY)
        def do_something
          raise NotImplementedError&.new
                ^^^^^^^^^^^^^^^^^^^ Use `AbstractMethodError` instead of `NotImplementedError` for abstract methods.
        end
      RUBY

      expect_correction(<<~RUBY)
        def do_something
          raise AbstractMethodError&.new
        end
      RUBY
    end

    it 'registers an offense when using `fail`' do
      expect_offense(<<~RUBY)
        def do_something
          fail NotImplementedError
               ^^^^^^^^^^^^^^^^^^^ Use `AbstractMethodError` instead of `NotImplementedError` for abstract methods.
        end
      RUBY

      expect_correction(<<~RUBY)
        def do_something
          fail AbstractMethodError
        end
      RUBY
    end

    it 'registers an offense for a singleton method' do
      expect_offense(<<~RUBY)
        def self.do_something
          raise NotImplementedError
                ^^^^^^^^^^^^^^^^^^^ Use `AbstractMethodError` instead of `NotImplementedError` for abstract methods.
        end
      RUBY

      expect_correction(<<~RUBY)
        def self.do_something
          raise AbstractMethodError
        end
      RUBY
    end

    it 'registers an offense for an endless method' do
      expect_offense(<<~RUBY)
        def do_something = raise(NotImplementedError)
                                 ^^^^^^^^^^^^^^^^^^^ Use `AbstractMethodError` instead of `NotImplementedError` for abstract methods.
      RUBY

      expect_correction(<<~RUBY)
        def do_something = raise(AbstractMethodError)
      RUBY
    end

    it 'does not register an offense when raising `NotImplementedError` conditionally' do
      expect_no_offenses(<<~RUBY)
        def do_something
          raise NotImplementedError unless supported?
        end
      RUBY
    end

    it 'does not register an offense when raising `NotImplementedError` for an unsupported argument' do
      expect_no_offenses(<<~RUBY)
        def do_something(arg)
          case arg
          when :foo
            foo
          else
            raise NotImplementedError
          end
        end
      RUBY
    end

    it 'does not register an offense when the method has other statements' do
      expect_no_offenses(<<~RUBY)
        def do_something
          foo
          raise NotImplementedError
        end
      RUBY
    end

    it 'does not register an offense when raising `NotImplementedError` outside of a method' do
      expect_no_offenses(<<~RUBY)
        raise NotImplementedError
      RUBY
    end

    it 'does not register an offense when raising a namespaced `NotImplementedError`' do
      expect_no_offenses(<<~RUBY)
        def do_something
          raise Foo::NotImplementedError
        end
      RUBY
    end

    it 'does not register an offense when raising `AbstractMethodError`' do
      expect_no_offenses(<<~RUBY)
        def do_something
          raise AbstractMethodError
        end
      RUBY
    end

    it 'does not register an offense when using `raise` without arguments' do
      expect_no_offenses(<<~RUBY)
        def do_something
          raise
        end
      RUBY
    end

    it 'does not register an offense for an empty method' do
      expect_no_offenses(<<~RUBY)
        def do_something
        end
      RUBY
    end

    it 'does not register an offense when rescuing `NotImplementedError`' do
      expect_no_offenses(<<~RUBY)
        def do_something
          foo
        rescue NotImplementedError
          bar
        end
      RUBY
    end
  end

  context 'when target ruby version <= 4.0', :ruby40 do
    it 'does not register an offense when a method only raises `NotImplementedError`' do
      expect_no_offenses(<<~RUBY)
        def do_something
          raise NotImplementedError
        end
      RUBY
    end
  end
end
