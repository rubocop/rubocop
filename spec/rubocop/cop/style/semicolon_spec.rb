# frozen_string_literal: true

RSpec.describe RuboCop::Cop::Style::Semicolon, :config do
  let(:cop_config) { { 'AllowAsExpressionSeparator' => false } }

  it 'registers an offense for a single expression' do
    expect_offense(<<~RUBY)
      puts "this is a test";
                           ^ Do not use semicolons to terminate expressions.
    RUBY

    expect_correction(<<~RUBY)
      puts "this is a test"
    RUBY
  end

  it 'registers an offense for several expressions' do
    expect_offense(<<~RUBY)
      puts "this is a test"; puts "So is this"
                           ^ Do not use semicolons to terminate expressions.
    RUBY

    expect_correction(<<~RUBY)
      puts "this is a test"
       puts "So is this"
    RUBY
  end

  it 'replaces a separator after a multiline string with a newline' do
    expect_offense(<<~'RUBY')
      foo = "foo \
        bar"; other
            ^ Do not use semicolons to terminate expressions.
    RUBY

    expect_correction(<<~'RUBY')
      foo = "foo \
        bar"
       other
    RUBY
  end

  it 'registers an offense for the separator but not a semicolon inside a string literal' do
    expect_offense(<<~RUBY)
      x = "foo;bar"; y = 2
                   ^ Do not use semicolons to terminate expressions.
    RUBY

    expect_correction(<<~RUBY)
      x = "foo;bar"
       y = 2
    RUBY
  end

  it 'only flags the expression separator after a block with local variables' do
    expect_offense(<<~RUBY)
      values.reduce { |a; b| a + b }; other
                                    ^ Do not use semicolons to terminate expressions.
    RUBY

    expect_correction(<<~RUBY)
      values.reduce { |a; b| a + b }
       other
    RUBY
  end

  it 'accepts a line break after the block-local variable separator' do
    expect_no_offenses(<<~RUBY)
      values.each do |value;
                      local|
        local = value
      end
    RUBY
  end

  it 'registers an offense for the separator but not a semicolon inside a regexp literal' do
    expect_offense(<<~RUBY)
      x = /a;b/; y = 2
               ^ Do not use semicolons to terminate expressions.
    RUBY

    expect_correction(<<~RUBY)
      x = /a;b/
       y = 2
    RUBY
  end

  it 'registers an offense without autocorrect when a heredoc is opened before the semicolon' do
    expect_offense(<<~RUBY)
      x = <<~TEXT; y = 2
                 ^ Do not use semicolons to terminate expressions.
        text
      TEXT
    RUBY

    expect_no_corrections
  end

  it 'registers an offense without autocorrect when heredocs are opened before and after the semicolon' do
    expect_offense(<<~RUBY)
      x = <<~ONE; y = <<~TWO
                ^ Do not use semicolons to terminate expressions.
        one
      ONE
        two
      TWO
    RUBY

    expect_no_corrections
  end

  it 'registers an offense and corrects when a heredoc is opened after the semicolon' do
    expect_offense(<<~RUBY)
      x = 1; y = <<~TEXT
           ^ Do not use semicolons to terminate expressions.
        text
      TEXT
    RUBY

    expect_correction(<<~RUBY)
      x = 1
       y = <<~TEXT
        text
      TEXT
    RUBY
  end

  it 'registers an offense and corrects a line-ending semicolon after a heredoc opening' do
    expect_offense(<<~RUBY)
      x = <<~TEXT;
                 ^ Do not use semicolons to terminate expressions.
        text
      TEXT
    RUBY

    expect_correction(<<~RUBY)
      x = <<~TEXT
        text
      TEXT
    RUBY
  end

  it 'registers an offense for one line method with two statements' do
    expect_offense(<<~RUBY)
      def foo(a) x(1); y(2); z(3); end
                                 ^ Do not use semicolons to terminate expressions.
                           ^ Do not use semicolons to terminate expressions.
                     ^ Do not use semicolons to terminate expressions.
    RUBY

    expect_correction(<<~RUBY)
      def foo(a) x(1)
       y(2)
       z(3)
       end
    RUBY
  end

  it 'registers an offense when using a semicolon between a closing parenthesis after a line break and a consequent expression' do
    expect_offense(<<~RUBY)
      foo(
        bar); baz
            ^ Do not use semicolons to terminate expressions.
    RUBY

    expect_correction(<<~RUBY)
      foo(
        bar)
       baz
    RUBY
  end

  it 'accepts semicolon before end if so configured' do
    expect_no_offenses('def foo(a) z(3); end')
  end

  it 'accepts semicolon after params if so configured' do
    expect_no_offenses('def foo(a); z(3) end')
  end

  it 'accepts one line method definitions' do
    expect_no_offenses(<<~RUBY)
      def foo1; x(3) end
      def initialize(*_); end
      def foo2() x(3); end
      def foo3; x(3); end
    RUBY
  end

  it 'accepts one line empty class definitions' do
    expect_no_offenses(<<~RUBY)
      # Prefer a single-line format for class ...
      class Foo < Exception; end

      class Bar; end
    RUBY
  end

  it 'accepts one line empty method definitions' do
    expect_no_offenses(<<~RUBY)
      # One exception to the rule are empty-body methods
      def no_op; end

      def foo; end
    RUBY
  end

  it 'accepts one line empty module definitions' do
    expect_no_offenses('module Foo; end')
  end

  it 'registers an offense for semicolon at the end no matter what' do
    expect_offense(<<~RUBY)
      module Foo; end;
                     ^ Do not use semicolons to terminate expressions.
    RUBY

    expect_correction(<<~RUBY)
      module Foo; end
    RUBY
  end

  it 'accepts semicolons inside strings' do
    expect_no_offenses(<<~RUBY)
      string = ";
      multi-line string"
    RUBY
  end

  it 'registers an offense for a semicolon at the beginning of a line' do
    expect_offense(<<~RUBY)
      ; puts 1
      ^ Do not use semicolons to terminate expressions.
    RUBY

    expect_correction(" puts 1\n")
  end

  it 'registers an offense for a semicolon at the beginning of a block' do
    expect_offense(<<~RUBY)
      foo {; bar }
           ^ Do not use semicolons to terminate expressions.
    RUBY

    expect_correction(<<~RUBY)
      foo { bar }
    RUBY
  end

  it 'registers an offense for a semicolon at the beginning of a lambda block' do
    expect_offense(<<~RUBY)
      foo -> {; bar }
              ^ Do not use semicolons to terminate expressions.
    RUBY

    expect_correction(<<~RUBY)
      foo -> { bar }
    RUBY
  end

  it 'registers an offense for a semicolon at the end of a block' do
    expect_offense(<<~RUBY)
      foo { bar; }
               ^ Do not use semicolons to terminate expressions.
    RUBY

    expect_correction(<<~RUBY)
      foo { bar }
    RUBY
  end

  it 'registers an offense for a semicolon at the middle of a block' do
    expect_offense(<<~RUBY)
      foo { bar; baz }
               ^ Do not use semicolons to terminate expressions.
    RUBY

    expect_correction(<<~RUBY)
      foo { bar
       baz }
    RUBY
  end

  it 'does not register an offense when using a comment containing a semicolon before a block' do
    expect_no_offenses(<<~RUBY)
      # ;
      foo {
      }
    RUBY
  end

  it 'registers an offense when a semicolon at before a closing brace of string interpolation' do
    expect_offense(<<~'RUBY')
      "#{foo;}"
            ^ Do not use semicolons to terminate expressions.
    RUBY

    expect_correction(<<~'RUBY')
      "#{foo}"
    RUBY
  end

  it 'registers an offense when a semicolon at after an opening brace of string interpolation' do
    expect_offense(<<~'RUBY')
      "#{;foo}"
         ^ Do not use semicolons to terminate expressions.
    RUBY

    expect_correction(<<~'RUBY')
      "#{foo}"
    RUBY
  end

  it 'registers an offense for range (`1..42`) with semicolon' do
    expect_offense(<<~RUBY)
      1..42;
           ^ Do not use semicolons to terminate expressions.
    RUBY

    expect_correction(<<~RUBY)
      1..42
    RUBY
  end

  it 'registers an offense for range (`1...42`) with semicolon' do
    expect_offense(<<~RUBY)
      1...42;
            ^ Do not use semicolons to terminate expressions.
    RUBY

    expect_correction(<<~RUBY)
      1...42
    RUBY
  end

  context 'Ruby >= 2.6', :ruby26 do
    it 'registers an offense for endless range with semicolon (irange only)' do
      expect_offense(<<~RUBY)
        42..;
            ^ Do not use semicolons to terminate expressions.
      RUBY

      expect_correction(<<~RUBY)
        (42..)
      RUBY
    end

    it 'registers an offense for endless range with semicolon (irange and erange)' do
      expect_offense(<<~RUBY)
        42..;
            ^ Do not use semicolons to terminate expressions.
        42...;
             ^ Do not use semicolons to terminate expressions.
      RUBY

      expect_correction(<<~RUBY)
        (42..)
        (42...)
      RUBY
    end

    it 'registers an offense for endless range with semicolon in the method definition' do
      expect_offense(<<~RUBY)
        def foo
          42..;
              ^ Do not use semicolons to terminate expressions.
        end
      RUBY

      expect_correction(<<~RUBY)
        def foo
          (42..)
        end
      RUBY
    end

    it 'does not register an offense for endless range without semicolon' do
      expect_no_offenses(<<~RUBY)
        42..
      RUBY
    end
  end

  it 'registers an offense for a method call with keyword arguments without parentheses when terminated with a semicolon' do
    expect_offense(<<~RUBY)
      m key: value;
                  ^ Do not use semicolons to terminate expressions.
      do_something
    RUBY

    expect_correction(<<~RUBY)
      m key: value
      do_something
    RUBY
  end

  it 'registers an offense for a method definition with an unparenthesized keyword parameter ' \
     'terminated with a semicolon' do
    expect_offense(<<~RUBY)
      def c a:;
              ^ Do not use semicolons to terminate expressions.
        d
      end
    RUBY

    expect_correction(<<~RUBY)
      def c a:
        d
      end
    RUBY
  end

  it 'registers an offense for a `case`/`in` hash pattern terminated with a semicolon', :ruby27 do
    expect_offense(<<~RUBY)
      case h
      in a:;
           ^ Do not use semicolons to terminate expressions.
        d
      end
    RUBY

    expect_correction(<<~RUBY)
      case h
      in a:
        d
      end
    RUBY
  end

  context 'Ruby >= 3.1', :ruby31 do
    it 'registers an offense for a method call using multiple hash value omission without parentheses when terminated with a semicolon' do
      expect_offense(<<~RUBY)
        m key1:, key2:;
                      ^ Do not use semicolons to terminate expressions.
        do_something
      RUBY

      expect_correction(<<~RUBY)
        m(key1:, key2:)
        do_something
      RUBY
    end

    it 'registers an offense for a method call using hash value omission with parentheses when terminated with a semicolon' do
      expect_offense(<<~RUBY)
        m(key:);
               ^ Do not use semicolons to terminate expressions.
        do_something
      RUBY

      expect_correction(<<~RUBY)
        m(key:)
        do_something
      RUBY
    end

    it 'registers an offense for a safe navigation method call using hash value omission without parentheses when terminated with a semicolon' do
      expect_offense(<<~RUBY)
        obj&.m key:;
                   ^ Do not use semicolons to terminate expressions.
        do_something
      RUBY

      expect_correction(<<~RUBY)
        obj&.m(key:)
        do_something
      RUBY
    end

    it 'registers an offense for a method call using hash value omission after a positional argument without parentheses when terminated with a semicolon' do
      expect_offense(<<~RUBY)
        m 1, key:;
                 ^ Do not use semicolons to terminate expressions.
        do_something
      RUBY

      expect_correction(<<~RUBY)
        m(1, key:)
        do_something
      RUBY
    end

    it 'registers an offense for a method call with a receiver using multiple hash value omission after positional arguments without parentheses when terminated with a semicolon' do
      expect_offense(<<~RUBY)
        obj.m 1, 2, key1:, key2:;
                                ^ Do not use semicolons to terminate expressions.
        do_something
      RUBY

      expect_correction(<<~RUBY)
        obj.m(1, 2, key1:, key2:)
        do_something
      RUBY
    end

    it 'registers an offense for a safe navigation method call using hash value omission after a positional argument without parentheses when terminated with a semicolon' do
      expect_offense(<<~RUBY)
        obj&.m 1, key:;
                      ^ Do not use semicolons to terminate expressions.
        do_something
      RUBY

      expect_correction(<<~RUBY)
        obj&.m(1, key:)
        do_something
      RUBY
    end

    it 'registers an offense for a method call using hash value omission without a space before the first argument when terminated with a semicolon' do
      expect_offense(<<~RUBY)
        m"str", key:;
                    ^ Do not use semicolons to terminate expressions.
        do_something
      RUBY

      expect_correction(<<~RUBY)
        m("str", key:)
        do_something
      RUBY
    end

    it 'registers an offense for `yield` using hash value omission without parentheses when terminated with a semicolon' do
      expect_offense(<<~RUBY)
        def foo(key)
          yield key:;
                    ^ Do not use semicolons to terminate expressions.
        end
      RUBY

      expect_correction(<<~RUBY)
        def foo(key)
          yield(key:)
        end
      RUBY
    end

    it 'registers an offense for `super` using hash value omission without parentheses when terminated with a semicolon' do
      expect_offense(<<~RUBY)
        def foo(key)
          super key:;
                    ^ Do not use semicolons to terminate expressions.
        end
      RUBY

      expect_correction(<<~RUBY)
        def foo(key)
          super(key:)
        end
      RUBY
    end
  end

  context 'with a multi-expression line without a semicolon' do
    it 'does not register an offense' do
      expect_no_offenses(<<~RUBY)
        def foo
          bar = baz if qux rescue quux
        end
      RUBY
    end
  end

  context 'when AllowAsExpressionSeparator is true' do
    let(:cop_config) { { 'AllowAsExpressionSeparator' => true } }

    it 'accepts a separator after a multiline string' do
      expect_no_offenses(<<~'RUBY')
        foo = "foo \
          bar"; other
      RUBY
    end

    it 'accepts several expressions' do
      expect_no_offenses('puts "this is a test"; puts "So is this"')
    end

    it 'accepts one line method with two statements' do
      expect_no_offenses('def foo(a) x(1); y(2); z(3); end')
    end
  end
end
