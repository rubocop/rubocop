# frozen_string_literal: true

RSpec.describe RuboCop::Cop::Style::ExplicitBlockArgument, :config do
  it 'registers an offense and corrects when block just yields its arguments' do
    expect_offense(<<~RUBY)
      def m
        items.something(first_arg) { |i| yield i }
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Consider using explicit block argument in the surrounding method's signature over `yield`.
      end
    RUBY

    expect_correction(<<~RUBY)
      def m(&block)
        items.something(first_arg, &block)
      end
    RUBY
  end

  it 'registers an offense but does not correct when the block contains a comment' do
    expect_offense(<<~RUBY)
      def m(items)
        items.each do |item|
        ^^^^^^^^^^^^^^^^^^^^ Consider using explicit block argument in the surrounding method's signature over `yield`.
          # Keep the original order.
          yield item
        end
      end
    RUBY

    expect_no_corrections
  end

  it 'registers an offense but does not correct when a heredoc ends inside the block' do
    expect_offense(<<~RUBY)
      def m(items)
        items.each(<<~TEXT) do |item|
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Consider using explicit block argument in the surrounding method's signature over `yield`.
          filter
        TEXT
          yield item
        end
      end
    RUBY

    expect_no_corrections
  end

  it 'registers an offense but does not correct when a heredoc opens inside the block' do
    expect_offense(<<~RUBY)
      def m(items)
        items.each { |item = <<~TEXT| yield item }
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Consider using explicit block argument in the surrounding method's signature over `yield`.
          fallback
        TEXT
      end
    RUBY

    expect_no_corrections
  end

  it 'corrects a block with a comment after the closing delimiter' do
    expect_offense(<<~RUBY)
      def m(items)
        items.each do |item|
        ^^^^^^^^^^^^^^^^^^^^ Consider using explicit block argument in the surrounding method's signature over `yield`.
          yield item
        end # All items have been visited.
      end
    RUBY

    expect_correction(<<~RUBY)
      def m(items, &block)
        items.each(&block) # All items have been visited.
      end
    RUBY
  end

  it 'registers an offense and corrects when multiple arguments are yielded' do
    expect_offense(<<~RUBY)
      def m
        items.something(first_arg) { |i, j| yield i, j }
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Consider using explicit block argument in the surrounding method's signature over `yield`.
      end
    RUBY

    expect_correction(<<~RUBY)
      def m(&block)
        items.something(first_arg, &block)
      end
    RUBY
  end

  it 'registers an offense and corrects when the last argument is a method call without parentheses' do
    expect_offense(<<~RUBY)
      def m
        foo Bar.new 1, 2 do
        ^^^^^^^^^^^^^^^^^^^ Consider using explicit block argument in the surrounding method's signature over `yield`.
          yield
        end
      end
    RUBY

    expect_correction(<<~RUBY)
      def m(&block)
        foo Bar.new(1, 2), &block
      end
    RUBY
  end

  it 'registers an offense and corrects when the last argument is an operator method call' do
    expect_offense(<<~RUBY)
      def m
        foo a + b do
        ^^^^^^^^^^^^ Consider using explicit block argument in the surrounding method's signature over `yield`.
          yield
        end
      end
    RUBY

    expect_correction(<<~RUBY)
      def m(&block)
        foo a + b, &block
      end
    RUBY
  end

  it 'does not register an offense when arguments are yielded in a different order' do
    expect_no_offenses(<<~RUBY)
      def m
        items.something(first_arg) { |i, j| yield j, i }
      end
    RUBY
  end

  it 'correctly corrects when method already has an explicit block argument' do
    expect_offense(<<~RUBY)
      def m(&blk)
        items.something { |i| yield i }
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Consider using explicit block argument in the surrounding method's signature over `yield`.
      end
    RUBY

    expect_correction(<<~RUBY)
      def m(&blk)
        items.something(&blk)
      end
    RUBY
  end

  it 'correctly corrects when the method call has a trailing comma in its argument list' do
    expect_offense(<<~RUBY)
      def m
        items.something(a, b,) { |i| yield i }
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Consider using explicit block argument in the surrounding method's signature over `yield`.
      end
    RUBY

    expect_correction(<<~RUBY)
      def m(&block)
        items.something(a, b, &block)
      end
    RUBY
  end

  it 'correctly corrects when using safe navigation method call' do
    expect_offense(<<~RUBY)
      def do_something
        array&.each do |row|
        ^^^^^^^^^^^^^^^^^^^^ Consider using explicit block argument in the surrounding method's signature over `yield`.
          yield row
        end
      end
    RUBY

    expect_correction(<<~RUBY)
      def do_something(&block)
        array&.each(&block)
      end
    RUBY
  end

  it 'registers an offense and corrects when using the shorthand call syntax with empty parentheses' do
    expect_offense(<<~RUBY)
      def do_something
        callable.() { |row| yield row }
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Consider using explicit block argument in the surrounding method's signature over `yield`.
      end
    RUBY

    expect_correction(<<~RUBY)
      def do_something(&block)
        callable.(&block)
      end
    RUBY
  end

  it 'registers an offense and corrects when calling a method with empty parentheses' do
    expect_offense(<<~RUBY)
      def do_something
        array.each() { |row| yield row }
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Consider using explicit block argument in the surrounding method's signature over `yield`.
      end
    RUBY

    expect_correction(<<~RUBY)
      def do_something(&block)
        array.each(&block)
      end
    RUBY
  end

  it 'registers an offense and corrects when calling `[]` with empty brackets' do
    expect_offense(<<~RUBY)
      def do_something
        foo[] { |row| yield row }
        ^^^^^^^^^^^^^^^^^^^^^^^^^ Consider using explicit block argument in the surrounding method's signature over `yield`.
      end
    RUBY

    expect_correction(<<~RUBY)
      def do_something(&block)
        foo[&block]
      end
    RUBY
  end

  it 'registers an offense and corrects when calling `[]` with a dot and no arguments' do
    expect_offense(<<~RUBY)
      def do_something
        foo.[] { |row| yield row }
        ^^^^^^^^^^^^^^^^^^^^^^^^^^ Consider using explicit block argument in the surrounding method's signature over `yield`.
      end
    RUBY

    expect_correction(<<~RUBY)
      def do_something(&block)
        foo.[](&block)
      end
    RUBY
  end

  it 'registers an offense and corrects when the method is named `[]`' do
    expect_offense(<<~RUBY)
      def []
        foo { |row| yield row }
        ^^^^^^^^^^^^^^^^^^^^^^^ Consider using explicit block argument in the surrounding method's signature over `yield`.
      end
    RUBY

    expect_correction(<<~RUBY)
      def [](&block)
        foo(&block)
      end
    RUBY
  end

  it 'registers an offense and corrects when method contains multiple `yield`s' do
    expect_offense(<<~RUBY)
      def m
        items.something { |i| yield i }
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Consider using explicit block argument in the surrounding method's signature over `yield`.

        if condition
          yield 2
        elsif other_condition
          3.times { yield }
          ^^^^^^^^^^^^^^^^^ Consider using explicit block argument in the surrounding method's signature over `yield`.
        else
          other_items.something { |i, j| yield i, j }
          ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Consider using explicit block argument in the surrounding method's signature over `yield`.
        end
      end
    RUBY

    expect_correction(<<~RUBY)
      def m(&block)
        items.something(&block)

        if condition
          yield 2
        elsif other_condition
          3.times(&block)
        else
          other_items.something(&block)
        end
      end
    RUBY
  end

  it 'does not register an offense when `yield` is not inside block' do
    expect_no_offenses(<<~RUBY)
      def m
        yield i
      end
    RUBY
  end

  it 'registers an offense and corrects when `yield` inside block has no arguments' do
    expect_offense(<<~RUBY)
      def m
        3.times { yield }
        ^^^^^^^^^^^^^^^^^ Consider using explicit block argument in the surrounding method's signature over `yield`.
      end
    RUBY

    expect_correction(<<~RUBY)
      def m(&block)
        3.times(&block)
      end
    RUBY
  end

  it 'registers an offense but does not correct when the method already has an argument named `block`' do
    expect_offense(<<~RUBY)
      def m(scope, block = nil)
        constraints(scope, block) { yield }
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Consider using explicit block argument in the surrounding method's signature over `yield`.
      end
    RUBY

    expect_no_corrections
  end

  it 'registers an offense but does not correct when the method assigns a local variable named `block`' do
    expect_offense(<<~RUBY)
      def m
        block = build
        3.times { yield }
        ^^^^^^^^^^^^^^^^^ Consider using explicit block argument in the surrounding method's signature over `yield`.
      end
    RUBY

    expect_no_corrections
  end

  it 'registers an offense and corrects when `yield` is inside block of `super`' do
    expect_offense(<<~RUBY)
      def do_something
        super { yield }
        ^^^^^^^^^^^^^^^ Consider using explicit block argument in the surrounding method's signature over `yield`.
      end
    RUBY

    expect_correction(<<~RUBY)
      def do_something(&block)
        super(&block)
      end
    RUBY
  end

  it 'does not register an offense when `yield` is the sole block body' do
    expect_no_offenses(<<~RUBY)
      def m
        items.something do |i|
          do_something
          yield i
        end
      end
    RUBY
  end

  it 'does not register an offense when `yield` arguments is not a prefix of block arguments' do
    expect_no_offenses(<<~RUBY)
      def m
        items.something { |i, j, k| yield j, k }
      end
    RUBY
  end

  it 'does not register an offense when there is more than one block argument and not all are yielded' do
    expect_no_offenses(<<~RUBY)
      def m
        items.something { |i, j| yield i }
      end
    RUBY
  end

  it 'does not register an offense when code is called outside of a method' do
    expect_no_offenses(<<~RUBY)
      render("partial") do
        yield
      end
    RUBY
  end

  it 'does not add extra parens when correcting' do
    expect_offense(<<~RUBY)
      def my_method()
        foo() { yield }
        ^^^^^^^^^^^^^^^ Consider using explicit block argument in the surrounding method's signature over `yield`.
      end
    RUBY

    expect_correction(<<~RUBY, loop: false)
      def my_method(&block)
        foo(&block)
      end
    RUBY
  end

  it 'does not add extra parens to `super` when correcting' do
    expect_offense(<<~RUBY)
      def my_method
        super() { yield }
        ^^^^^^^^^^^^^^^^^ Consider using explicit block argument in the surrounding method's signature over `yield`.
      end
    RUBY

    expect_correction(<<~RUBY, loop: false)
      def my_method(&block)
        super(&block)
      end
    RUBY
  end

  it 'adds to the existing arguments when correcting' do
    expect_offense(<<~RUBY)
      def my_method(x)
        foo(x) { yield }
        ^^^^^^^^^^^^^^^^ Consider using explicit block argument in the surrounding method's signature over `yield`.
      end
    RUBY

    expect_correction(<<~RUBY)
      def my_method(x, &block)
        foo(x, &block)
      end
    RUBY
  end

  it 'registers an offense when using arguments with zsuper in a method definition' do
    expect_offense(<<~RUBY)
      def my_method(x, y = 42, *args, **options)
        super { yield }
        ^^^^^^^^^^^^^^^ Consider using explicit block argument in the surrounding method's signature over `yield`.
      end
    RUBY

    expect_correction(<<~RUBY)
      def my_method(x, y = 42, *args, **options, &block)
        super(x, y, *args, **options, &block)
      end
    RUBY
  end

  it 'registers an offense when using arguments with zsuper in a singleton method definition' do
    expect_offense(<<~RUBY)
      def self.my_method(x, y = 42, *args, **options)
        super { yield }
        ^^^^^^^^^^^^^^^ Consider using explicit block argument in the surrounding method's signature over `yield`.
      end
    RUBY

    expect_correction(<<~RUBY)
      def self.my_method(x, y = 42, *args, **options, &block)
        super(x, y, *args, **options, &block)
      end
    RUBY
  end

  it 'registers an offense when using keyword arguments with zsuper' do
    expect_offense(<<~RUBY)
      def my_method(x, k: 1, j:)
        super { yield }
        ^^^^^^^^^^^^^^^ Consider using explicit block argument in the surrounding method's signature over `yield`.
      end
    RUBY

    expect_correction(<<~RUBY)
      def my_method(x, k: 1, j:, &block)
        super(x, k: k, j: j, &block)
      end
    RUBY
  end

  it 'does not register an offense when the method uses argument forwarding', :ruby27 do
    expect_no_offenses(<<~RUBY)
      def my_method(...)
        bar { |x| yield x }
      end
    RUBY
  end

  it 'does not register an offense when the method uses argument forwarding with zsuper', :ruby30 do
    expect_no_offenses(<<~RUBY)
      def my_method(a, ...)
        super { yield }
      end
    RUBY
  end

  it 'registers an offense when using a no keywords argument with zsuper', :ruby27 do
    expect_offense(<<~RUBY)
      def my_method(x, **nil)
        super { yield }
        ^^^^^^^^^^^^^^^ Consider using explicit block argument in the surrounding method's signature over `yield`.
      end
    RUBY

    expect_correction(<<~RUBY)
      def my_method(x, **nil, &block)
        super(x, &block)
      end
    RUBY
  end

  it 'registers an offense when using a block argument with zsuper' do
    expect_offense(<<~RUBY)
      def my_method(x, &blk)
        super { yield }
        ^^^^^^^^^^^^^^^ Consider using explicit block argument in the surrounding method's signature over `yield`.
      end
    RUBY

    expect_correction(<<~RUBY)
      def my_method(x, &blk)
        super(x, &blk)
      end
    RUBY
  end

  it 'registers an offense but does not correct when using a destructuring argument with zsuper' do
    expect_offense(<<~RUBY)
      def my_method((a, b))
        super { yield }
        ^^^^^^^^^^^^^^^ Consider using explicit block argument in the surrounding method's signature over `yield`.
      end
    RUBY

    expect_no_corrections
  end

  context 'Ruby >= 3.2', :ruby32 do
    it 'registers an offense when using anonymous arguments with zsuper' do
      expect_offense(<<~RUBY)
        def my_method(*, **)
          super { yield }
          ^^^^^^^^^^^^^^^ Consider using explicit block argument in the surrounding method's signature over `yield`.
        end
      RUBY

      expect_correction(<<~RUBY)
        def my_method(*, **, &block)
          super(*, **, &block)
        end
      RUBY
    end
  end

  context 'Ruby <= 3.1', :ruby31, unsupported_on: :prism do
    it 'registers an offense but does not correct when using anonymous arguments with zsuper' do
      expect_offense(<<~RUBY)
        def my_method(*, **)
          super { yield }
          ^^^^^^^^^^^^^^^ Consider using explicit block argument in the surrounding method's signature over `yield`.
        end
      RUBY

      expect_no_corrections
    end
  end

  it 'registers an offense and corrects when there are two methods with the same implementation and name' do
    expect_offense(<<~RUBY)
      def foo
        bar { |baz| yield baz }
        ^^^^^^^^^^^^^^^^^^^^^^^ Consider using explicit block argument in the surrounding method's signature over `yield`.
      end

      def foo
        bar { |baz| yield baz }
        ^^^^^^^^^^^^^^^^^^^^^^^ Consider using explicit block argument in the surrounding method's signature over `yield`.
      end
    RUBY

    expect_correction(<<~RUBY)
      def foo(&block)
        bar(&block)
      end

      def foo(&block)
        bar(&block)
      end
    RUBY
  end

  it 'registers an offense when there are nested method definitions' do
    expect_offense(<<~RUBY)
      def foo
        def bar.baz
          qux { |quux| yield quux }
          ^^^^^^^^^^^^^^^^^^^^^^^^^ Consider using explicit block argument in the surrounding method's signature over `yield`.
        end
      end
    RUBY

    expect_correction(<<~RUBY)
      def foo
        def bar.baz(&block)
          qux(&block)
        end
      end
    RUBY
  end
end
