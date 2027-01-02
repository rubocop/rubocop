# frozen_string_literal: true

RSpec.describe RuboCop::Cop::Lint::RescueException, :config do
  it 'registers an offense for rescue from Exception' do
    expect_offense(<<~RUBY)
      begin
        something
      rescue Exception
      ^^^^^^^^^^^^^^^^ Avoid rescuing the `Exception` class. Perhaps you meant to rescue `StandardError`?
        #do nothing
      end
    RUBY
  end

  it 'registers an offense for rescue with ::Exception' do
    expect_offense(<<~RUBY)
      begin
        something
      rescue ::Exception
      ^^^^^^^^^^^^^^^^^^ Avoid rescuing the `Exception` class. Perhaps you meant to rescue `StandardError`?
        #do nothing
      end
    RUBY
  end

  it 'registers an offense for rescue with StandardError, Exception' do
    expect_offense(<<~RUBY)
      begin
        something
      rescue StandardError, Exception
      ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Avoid rescuing the `Exception` class. Perhaps you meant to rescue `StandardError`?
        #do nothing
      end
    RUBY
  end

  it 'registers an offense for rescue with Exception => e' do
    expect_offense(<<~RUBY)
      begin
        something
      rescue Exception => e
      ^^^^^^^^^^^^^^^^^^^^^ Avoid rescuing the `Exception` class. Perhaps you meant to rescue `StandardError`?
        #do nothing
      end
    RUBY
  end

  it 'does not register an offense for rescue from `Exception` and re-raise with `raise`' do
    expect_no_offenses(<<~RUBY)
      begin
        something
      rescue Exception
        handle_exception
        raise
      end
    RUBY
  end

  it 'does not register an offense for rescue with `Exception => e` and re-raise with `raise`' do
    expect_no_offenses(<<~RUBY)
      begin
        something
      rescue Exception => e
        handle_exception
        raise(e)
      end
    RUBY
  end

  it 'does not register an offense for rescue from `Exception` and re-raise with `fail`' do
    expect_no_offenses(<<~RUBY)
      begin
        something
      rescue Exception
        handle_exception
        fail
      end
    RUBY
  end

  it 'does not register an offense for rescue with `Exception => e` and re-raise with `fail`' do
    expect_no_offenses(<<~RUBY)
      begin
        something
      rescue Exception => e
        handle_exception
        fail(e)
      end
    RUBY
  end

  it 'registers an offense for rescue from `Exception` and a conditional `raise`' do
    expect_offense(<<~RUBY)
      begin
        something
      rescue Exception
      ^^^^^^^^^^^^^^^^ Avoid rescuing the `Exception` class. Perhaps you meant to rescue `StandardError`?
        raise if condition
      end
    RUBY
  end

  it 'registers an offense for rescue from `Exception` and `raise` in one branch of a ternary' do
    expect_offense(<<~RUBY)
      begin
        something
      rescue Exception
      ^^^^^^^^^^^^^^^^ Avoid rescuing the `Exception` class. Perhaps you meant to rescue `StandardError`?
        condition ? raise : handle_exception
      end
    RUBY
  end

  it 'registers an offense for rescue from `Exception` and `raise` in a lambda' do
    expect_offense(<<~RUBY)
      begin
        something
      rescue Exception
      ^^^^^^^^^^^^^^^^ Avoid rescuing the `Exception` class. Perhaps you meant to rescue `StandardError`?
        handler = -> { raise }
      end
    RUBY
  end

  it 'registers an offense for rescue from `Exception` and `raise` sent to a receiver' do
    expect_offense(<<~RUBY)
      begin
        something
      rescue Exception
      ^^^^^^^^^^^^^^^^ Avoid rescuing the `Exception` class. Perhaps you meant to rescue `StandardError`?
        queue.raise(worker)
      end
    RUBY
  end

  it 'registers an offense for rescue from `Exception` and a conditional `return` before `raise`' do
    expect_offense(<<~RUBY)
      def foo
        something
      rescue Exception
      ^^^^^^^^^^^^^^^^ Avoid rescuing the `Exception` class. Perhaps you meant to rescue `StandardError`?
        return if condition
        raise
      end
    RUBY
  end

  it 'registers an offense for rescue from `Exception` and a conditional `next` before `raise`' do
    expect_offense(<<~RUBY)
      items.each do |item|
        item.something
      rescue Exception
      ^^^^^^^^^^^^^^^^ Avoid rescuing the `Exception` class. Perhaps you meant to rescue `StandardError`?
        next if condition
        raise
      end
    RUBY
  end

  it 'registers an offense for rescue from `Exception` and a conditional `break` before `raise`' do
    expect_offense(<<~RUBY)
      items.each do |item|
        item.something
      rescue Exception
      ^^^^^^^^^^^^^^^^ Avoid rescuing the `Exception` class. Perhaps you meant to rescue `StandardError`?
        break if condition
        raise
      end
    RUBY
  end

  it 'registers an offense for rescue from `Exception` and a conditional `throw` before `raise`' do
    expect_offense(<<~RUBY)
      begin
        something
      rescue Exception
      ^^^^^^^^^^^^^^^^ Avoid rescuing the `Exception` class. Perhaps you meant to rescue `StandardError`?
        throw :done if condition
        raise
      end
    RUBY
  end

  it 'registers an offense for rescue from `Exception` and a `return` in a block before `raise`' do
    expect_offense(<<~RUBY)
      def foo
        something
      rescue Exception
      ^^^^^^^^^^^^^^^^ Avoid rescuing the `Exception` class. Perhaps you meant to rescue `StandardError`?
        items.each { |item| return if item.nil? }
        raise
      end
    RUBY
  end

  it 'does not register an offense for rescue from `Exception` and `next` in a block before `raise`' do
    expect_no_offenses(<<~RUBY)
      begin
        something
      rescue Exception
        items.each { |item| next if item.nil? }
        raise
      end
    RUBY
  end

  it 'does not register an offense for rescue from `Exception` and `return` in a lambda before `raise`' do
    expect_no_offenses(<<~RUBY)
      begin
        something
      rescue Exception
        handler = -> { return if condition }
        raise
      end
    RUBY
  end

  it 'does not register an offense for rescue from `Exception` and a conditional `retry` before `raise`' do
    expect_no_offenses(<<~RUBY)
      begin
        something
      rescue Exception
        retry if retryable?
        raise
      end
    RUBY
  end

  it 'does not register an offense for rescue from `Exception` and only a `raise`' do
    expect_no_offenses(<<~RUBY)
      begin
        something
      rescue Exception
        raise
      end
    RUBY
  end

  it 'does not register an offense for rescue with no class' do
    expect_no_offenses(<<~RUBY)
      begin
        something
        return
      rescue
        file.close
      end
    RUBY
  end

  it 'does not register an offense for rescue with no class and => e' do
    expect_no_offenses(<<~RUBY)
      begin
        something
        return
      rescue => e
        file.close
      end
    RUBY
  end

  it 'does not register an offense for rescue with other class' do
    expect_no_offenses(<<~RUBY)
      begin
        something
        return
      rescue ArgumentError => e
        file.close
      end
    RUBY
  end

  it 'does not register an offense for rescue with other classes' do
    expect_no_offenses(<<~RUBY)
      begin
        something
        return
      rescue EOFError, ArgumentError => e
        file.close
      end
    RUBY
  end

  it 'does not register an offense for rescue with a module prefix' do
    expect_no_offenses(<<~RUBY)
      begin
        something
        return
      rescue Test::Exception => e
        file.close
      end
    RUBY
  end

  it 'does not crash when the splat operator is used in a rescue' do
    expect_no_offenses(<<~RUBY)
      ERRORS = [Exception]
      begin
        a = 3 / 0
      rescue *ERRORS
        puts e
      end
    RUBY
  end

  it 'does not crash when the namespace of a rescued class is in a local variable' do
    expect_no_offenses(<<~RUBY)
      adapter = current_adapter
      begin
      rescue adapter::ParseError
      end
    RUBY
  end
end
