# frozen_string_literal: true

RSpec.describe RuboCop::Cop::Style::NestedTernaryOperator, :config do
  it 'registers an offense and corrects for a nested ternary operator expression' do
    expect_offense(<<~RUBY)
      a ? (b ? b1 : b2) : a2
           ^^^^^^^^^^^ Ternary operators must not be nested. Prefer `if` or `else` constructs instead.
    RUBY

    expect_correction(<<~RUBY)
      if a
      b ? b1 : b2
      else
      a2
      end
    RUBY
  end

  it 'registers an offense and corrects for a nested ternary operator expression with block' do
    expect_offense(<<~RUBY)
      cond ? foo : bar(foo.a ? foo.b : foo) { |e, k| e.nil? ? nil : e[k] }
                                                     ^^^^^^^^^^^^^^^^^^^ Ternary operators must not be nested. Prefer `if` or `else` constructs instead.
                       ^^^^^^^^^^^^^^^^^^^ Ternary operators must not be nested. Prefer `if` or `else` constructs instead.
    RUBY

    expect_correction(<<~RUBY)
      if cond
      foo
      else
      bar(foo.a ? foo.b : foo) { |e, k| e.nil? ? nil : e[k] }
      end
    RUBY
  end

  it 'registers an offense and corrects for a nested ternary operator expression with no parentheses on the outside' do
    expect_offense(<<~RUBY)
      x ? y + (z ? 1 : 0) : nil
               ^^^^^^^^^ Ternary operators must not be nested. Prefer `if` or `else` constructs instead.
    RUBY

    expect_correction(<<~RUBY)
      if x
      y + (z ? 1 : 0)
      else
      nil
      end
    RUBY
  end

  it 'registers an offense when a ternary operator has a nested ternary operator within an `if`' do
    expect_offense(<<~RUBY)
      a ? (
        if b
          c ? 1 : 2
          ^^^^^^^^^ Ternary operators must not be nested. Prefer `if` or `else` constructs instead.
        end
      ) : 3
    RUBY

    expect_correction(<<~RUBY)
      if a

        if b
          c ? 1 : 2
        end

      else
      3
      end
    RUBY
  end

  it 'accepts a non-nested ternary operator within an if' do
    expect_no_offenses(<<~RUBY)
      a = if x
        cond ? b : c
      else
        d
      end
    RUBY
  end

  it 'can handle multiple nested ternaries' do
    expect_offense(<<~RUBY)
      a ? b : c ? d : e ? f : g
                      ^^^^^^^^^ Ternary operators must not be nested. Prefer `if` or `else` constructs instead.
              ^^^^^^^^^^^^^^^^^ Ternary operators must not be nested. Prefer `if` or `else` constructs instead.
    RUBY

    expect_correction(<<~RUBY)
      if a
      b
      else
      if c
      d
      else
      e ? f : g
      end
      end
    RUBY
  end

  it 'registers an offense and corrects when ternary operators are nested and the inner condition is parenthesized' do
    expect_offense(<<~RUBY)
      foo ? (bar && baz) ? qux : quux : corge
            ^^^^^^^^^^^^^^^^^^^^^^^^^ Ternary operators must not be nested. Prefer `if` or `else` constructs instead.
    RUBY

    expect_correction(<<~RUBY)
      if foo
      (bar && baz) ? qux : quux
      else
      corge
      end
    RUBY
  end

  it 'registers an offense and corrects when the ternary is the unparenthesized argument of a method call' do
    expect_offense(<<~RUBY)
      puts a ? (b ? 1 : 2) : 3
                ^^^^^^^^^ Ternary operators must not be nested. Prefer `if` or `else` constructs instead.
    RUBY

    expect_correction(<<~RUBY)
      puts (if a
      b ? 1 : 2
      else
      3
      end)
    RUBY
  end

  it 'registers an offense and corrects when the ternary is the value of `return`' do
    expect_offense(<<~RUBY)
      return a ? (b ? 1 : 2) : 3
                  ^^^^^^^^^ Ternary operators must not be nested. Prefer `if` or `else` constructs instead.
    RUBY

    expect_correction(<<~RUBY)
      return (if a
      b ? 1 : 2
      else
      3
      end)
    RUBY
  end

  it 'registers an offense and corrects when the ternary is the operand of `not`' do
    expect_offense(<<~RUBY)
      not a ? (b ? 1 : 2) : 3
               ^^^^^^^^^ Ternary operators must not be nested. Prefer `if` or `else` constructs instead.
    RUBY

    expect_correction(<<~RUBY)
      not (if a
      b ? 1 : 2
      else
      3
      end)
    RUBY
  end

  it 'registers an offense and corrects when the ternary is the operand of `defined?`' do
    expect_offense(<<~RUBY)
      defined? a ? (b ? 1 : 2) : 3
                    ^^^^^^^^^ Ternary operators must not be nested. Prefer `if` or `else` constructs instead.
    RUBY

    expect_correction(<<~RUBY)
      defined? (if a
      b ? 1 : 2
      else
      3
      end)
    RUBY
  end

  it 'registers an offense and corrects when the ternary is the parenthesized operand of `not`' do
    expect_offense(<<~RUBY)
      not(a ? (b ? 1 : 2) : 3)
               ^^^^^^^^^ Ternary operators must not be nested. Prefer `if` or `else` constructs instead.
    RUBY

    expect_correction(<<~RUBY)
      not(if a
      b ? 1 : 2
      else
      3
      end)
    RUBY
  end

  it 'registers an offense and corrects when the ternary is a later unparenthesized argument of a method call' do
    expect_offense(<<~RUBY)
      puts x, a ? (b ? 1 : 2) : 3
                   ^^^^^^^^^ Ternary operators must not be nested. Prefer `if` or `else` constructs instead.
    RUBY

    expect_correction(<<~RUBY)
      puts x, if a
      b ? 1 : 2
      else
      3
      end
    RUBY
  end

  it 'registers an offense and corrects without touching parentheses that do not wrap the whole branch' do
    expect_offense(<<~RUBY)
      p(a ? (b ? 1 : 2) + (c) : 3)
             ^^^^^^^^^ Ternary operators must not be nested. Prefer `if` or `else` constructs instead.
    RUBY

    expect_correction(<<~RUBY)
      p(if a
      (b ? 1 : 2) + (c)
      else
      3
      end)
    RUBY
  end

  it 'registers an offense but does not correct when the ternary contains a heredoc' do
    expect_offense(<<~RUBY)
      x ? <<~A.map { |l| y ? l : 1 }.join : 2
                         ^^^^^^^^^ Ternary operators must not be nested. Prefer `if` or `else` constructs instead.
        a
      A
    RUBY

    expect_no_corrections
  end

  it 'registers an offense but does not correct when a heredoc opens before the ternary' do
    expect_offense(<<~RUBY)
      foo(<<~A, x ? (y ? 1 : 2) : 3)
                     ^^^^^^^^^ Ternary operators must not be nested. Prefer `if` or `else` constructs instead.
        a
      A
    RUBY

    expect_no_corrections
  end
end
