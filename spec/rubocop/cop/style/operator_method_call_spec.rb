# frozen_string_literal: true

RSpec.describe RuboCop::Cop::Style::OperatorMethodCall, :config do
  described_class::RESTRICT_ON_SEND.each do |operator_method|
    it "registers an offense when using `foo.#{operator_method} bar`" do
      expect_offense(<<~RUBY, operator_method: operator_method)
        foo.#{operator_method} bar
           ^ Redundant dot detected.
      RUBY

      expect_correction(<<~RUBY)
        foo #{operator_method} bar
      RUBY
    end

    it "registers an offense when using `foo.#{operator_method}bar`" do
      expect_offense(<<~RUBY, operator_method: operator_method)
        foo.#{operator_method}bar
           ^ Redundant dot detected.
      RUBY

      expect_correction(<<~RUBY)
        foo #{operator_method} bar
      RUBY
    end

    it "does not register an offense when using `foo #{operator_method} bar`" do
      expect_no_offenses(<<~RUBY)
        foo #{operator_method} bar
      RUBY
    end

    it "registers an offense when using `foo.#{operator_method} 42`" do
      expect_offense(<<~RUBY)
        foo.#{operator_method} 42
           ^ Redundant dot detected.
      RUBY

      expect_correction(<<~RUBY)
        foo #{operator_method} 42
      RUBY
    end

    it "registers an offense when using `foo bar.#{operator_method} baz`" do
      expect_offense(<<~RUBY)
        foo bar.#{operator_method} baz
               ^ Redundant dot detected.
      RUBY

      expect_correction(<<~RUBY)
        foo bar #{operator_method} baz
      RUBY
    end

    it "registers an offense when using `foo.#{operator_method}(bar)`" do
      expect_offense(<<~RUBY, operator_method: operator_method)
        foo.#{operator_method}(bar)
           ^ Redundant dot detected.
      RUBY

      # Redundant parentheses in `(bar)` are left to `Style/RedundantParentheses` to fix.
      expect_correction(<<~RUBY)
        foo #{operator_method} (bar)
      RUBY
    end

    it "registers an offense when using `foo.#{operator_method}(bar)` as the first method argument" do
      expect_offense(<<~RUBY, operator_method: operator_method)
        do_something(foo.#{operator_method}(bar))
                        ^ Redundant dot detected.
      RUBY

      expect_correction(<<~RUBY)
        do_something(foo #{operator_method} (bar))
      RUBY
    end

    it "registers an offense when chaining `foo.bar.#{operator_method}(baz).round(2)`" do
      expect_offense(<<~RUBY, operator_method: operator_method)
        foo.bar.#{operator_method}(baz).quux(2)
               ^ Redundant dot detected.
      RUBY

      expect_correction(<<~RUBY)
        (foo.bar #{operator_method} baz).quux(2)
      RUBY
    end

    it 'does not register an offense when using multiple arguments' do
      expect_no_offenses(<<~RUBY)
        foo.#{operator_method}(bar, baz)
      RUBY
    end
  end

  it 'registers an offense when using `foo.==({})`' do
    expect_offense(<<~RUBY)
      foo.==({})
         ^ Redundant dot detected.
    RUBY

    expect_correction(<<~RUBY)
      foo == ({})
    RUBY
  end

  it 'registers an offense when using `foo.+(bar)` as an operand of `&&`' do
    expect_offense(<<~RUBY)
      baz && foo.+(bar)
                ^ Redundant dot detected.
    RUBY

    expect_correction(<<~RUBY)
      baz && foo + (bar)
    RUBY
  end

  it 'registers an offense when using `foo.+(bar)` as the right operand of another operator' do
    expect_offense(<<~RUBY)
      baz * foo.+(bar)
               ^ Redundant dot detected.
    RUBY

    expect_correction(<<~RUBY)
      baz * (foo + bar)
    RUBY
  end

  it 'registers offenses when using `foo.+ bar` as the right operand of another operator' do
    expect_offense(<<~RUBY)
      c.- a.- b
           ^ Redundant dot detected.
       ^ Redundant dot detected.
    RUBY

    expect_correction(<<~RUBY)
      c - (a - b)
    RUBY
  end

  it 'registers an offense when using `foo.+(bar)` with a multiline argument' do
    expect_offense(<<~RUBY)
      foo.+(
         ^ Redundant dot detected.
        bar
      )
    RUBY

    expect_correction(<<~RUBY)
      foo + (
        bar
      )
    RUBY
  end

  it 'does not register an offense when a leading dot continues the call' do
    expect_no_offenses(<<~RUBY)
      foo
        .!=(nil)
    RUBY
  end

  it 'does not register an offense when a trailing dot continues the call' do
    expect_no_offenses(<<~RUBY)
      foo.
        +(1)
    RUBY
  end

  it 'corrects an operator on the last line of a multiline receiver' do
    expect_offense(<<~RUBY)
      foo(
        bar
      ).+(1)
       ^ Redundant dot detected.
    RUBY

    expect_correction(<<~RUBY)
      foo(
        bar
      ) + (1)
    RUBY
  end

  it 'registers an offense when using `foo.+ @bar.to_s`' do
    expect_offense(<<~RUBY)
      foo.+ @bar.to_s
         ^ Redundant dot detected.
    RUBY

    expect_correction(<<~RUBY)
      foo + @bar.to_s
    RUBY
  end

  it 'registers an offense and corrects when using `foo./(bar)`' do
    expect_offense(<<~RUBY)
      foo./(bar)
         ^ Redundant dot detected.
    RUBY

    expect_correction(<<~RUBY)
      foo / (bar)
    RUBY
  end

  it 'registers an offense and corrects when using `foo./ (bar)`' do
    expect_offense(<<~RUBY)
      foo./ (bar)
         ^ Redundant dot detected.
    RUBY

    expect_correction(<<~RUBY)
      foo / (bar)
    RUBY
  end

  it 'does not register an offense when using `foo.+(@bar).to_s`' do
    expect_no_offenses(<<~RUBY)
      foo.+(@bar).to_s
    RUBY
  end

  it 'does not register an offense when using `foo.+@bar`' do
    expect_no_offenses(<<~RUBY)
      foo.+@ bar
    RUBY
  end

  it 'does not register an offense when using `foo.-@bar`' do
    expect_no_offenses(<<~RUBY)
      foo.-@ bar
    RUBY
  end

  it 'does not register an offense when using `foo.!@bar`' do
    expect_no_offenses(<<~RUBY)
      foo.!@ bar
    RUBY
  end

  it 'does not register an offense when using `foo.~@bar`' do
    expect_no_offenses(<<~RUBY)
      foo.~@ bar
    RUBY
  end

  it 'does not register an offense when using `foo.`bar`' do
    expect_no_offenses(<<~RUBY)
      foo.` bar
    RUBY
  end

  it 'does not register an offense when using `Foo.+(bar)`' do
    expect_no_offenses(<<~RUBY)
      Foo.+(bar)
    RUBY
  end

  it 'does not register an offense when using `foo.!(bar)`' do
    expect_no_offenses(<<~RUBY)
      foo.!(bar)
    RUBY
  end

  it 'does not register an offense when using `foo.~ bar`' do
    expect_no_offenses(<<~RUBY)
      foo.~ bar
    RUBY
  end

  it 'does not register an offense when using `obj.!`' do
    expect_no_offenses(<<~RUBY)
      obj.!
    RUBY
  end

  it 'does not register an offense when using forwarding method arguments', :ruby27 do
    expect_no_offenses(<<~RUBY)
      def foo(...)
        bar.==(...)
      end
    RUBY
  end

  it 'does not register an offense when the operator method call has a `do` block' do
    expect_no_offenses(<<~RUBY)
      pool.<< [1, 2] do
        foo
      end
    RUBY
  end

  it 'does not register an offense when the operator method call has a brace block' do
    expect_no_offenses(<<~RUBY)
      pool.<<([1, 2]) { foo }
    RUBY
  end

  it 'does not register an offense when using named block forwarding' do
    expect_no_offenses(<<~RUBY)
      def foo(&blk)
        bar.==(&blk)
      end
    RUBY
  end

  it 'does not register an offense when using anonymous block forwarding', :ruby31 do
    expect_no_offenses(<<~RUBY)
      def foo(&)
        bar.==(&)
      end
    RUBY
  end

  it 'does not register an offense when using named rest arguments forwarding' do
    expect_no_offenses(<<~RUBY)
      def foo(*args)
        bar.==(*args)
      end
    RUBY
  end

  it 'does not register an offense when using anonymous rest arguments forwarding', :ruby32 do
    expect_no_offenses(<<~RUBY)
      def foo(*)
        bar.==(*)
      end
    RUBY
  end

  it 'does not register an offense when using keyword arguments' do
    expect_no_offenses(<<~RUBY)
      foo.<<(bar: 1)
      foo.<< bar: 1
      foo.<<(:bar => 1, **baz)
    RUBY
  end

  it 'registers an offense when using a hash literal with braces' do
    expect_offense(<<~RUBY)
      foo.<<({ bar: 1 })
         ^ Redundant dot detected.
    RUBY

    expect_correction(<<~RUBY)
      foo << ({ bar: 1 })
    RUBY
  end

  it 'does not register an offense when named anonymous keyword rest arguments forwarding' do
    expect_no_offenses(<<~RUBY)
      def foo(**kwargs)
        bar.==(**kwargs)
      end
    RUBY
  end

  it 'does not register an offense when using anonymous keyword rest arguments forwarding', :ruby32 do
    expect_no_offenses(<<~RUBY)
      def foo(**)
        bar.==(**)
      end
    RUBY
  end

  it 'registers an offense and removes a trailing comma in the parentheses' do
    expect_offense(<<~RUBY)
      foo.+(
         ^ Redundant dot detected.
        bar,
      )
    RUBY

    expect_correction(<<~RUBY)
      foo + (
        bar
      )
    RUBY
  end

  it 'removes a trailing comma after a heredoc argument' do
    expect_offense(<<~RUBY)
      foo.+(<<~TEXT,
         ^ Redundant dot detected.
        text
      TEXT
      )
    RUBY

    expect_correction(<<~RUBY)
      foo + (<<~TEXT
        text
      TEXT
      )
    RUBY
  end

  it 'removes a trailing comma before a comment' do
    expect_offense(<<~RUBY)
      foo.+(bar, # comment
         ^ Redundant dot detected.
      )
    RUBY

    expect_correction(<<~RUBY)
      foo + (bar # comment
      )
    RUBY
  end

  it 'registers an offense and removes a trailing comma in the parentheses of a chained call' do
    expect_offense(<<~RUBY)
      foo.+(bar, ).baz
         ^ Redundant dot detected.
    RUBY

    expect_correction(<<~RUBY)
      (foo + bar).baz
    RUBY
  end

  it 'wraps a lower-precedence binary operator rhs in parentheses' do
    expect_offense(<<~RUBY)
      2.* 3 + 4
       ^ Redundant dot detected.
    RUBY

    expect_correction(<<~RUBY)
      2 * (3 + 4)
    RUBY
  end

  it 'wraps a same-precedence left-associative binary operator rhs in parentheses' do
    expect_offense(<<~RUBY)
      10.- 3 - 2
        ^ Redundant dot detected.
    RUBY

    expect_correction(<<~RUBY)
      10 - (3 - 2)
    RUBY
  end

  it 'does not wrap a higher-precedence binary operator rhs in parentheses' do
    expect_offense(<<~RUBY)
      2.+ 3 * 4
       ^ Redundant dot detected.
    RUBY

    expect_correction(<<~RUBY)
      2 + 3 * 4
    RUBY
  end

  it 'does not wrap a right-associative `**` rhs in parentheses for `**`' do
    expect_offense(<<~RUBY)
      2.** 3 ** 4
       ^ Redundant dot detected.
    RUBY

    expect_correction(<<~RUBY)
      2 ** 3 ** 4
    RUBY
  end

  it 'wraps a lower-precedence rhs in parentheses for `**`' do
    expect_offense(<<~RUBY)
      2.** 3 * 4
       ^ Redundant dot detected.
    RUBY

    expect_correction(<<~RUBY)
      2 ** (3 * 4)
    RUBY
  end

  it 'wraps an assignment rhs in parentheses' do
    expect_offense(<<~RUBY)
      a.+ b = 1
       ^ Redundant dot detected.
    RUBY

    expect_correction(<<~RUBY)
      a + (b = 1)
    RUBY
  end

  it 'wraps an operator assignment rhs in parentheses' do
    expect_offense(<<~RUBY)
      a.+ b += 1
       ^ Redundant dot detected.
    RUBY

    expect_correction(<<~RUBY)
      a + (b += 1)
    RUBY
  end

  it 'wraps a setter method call rhs in parentheses' do
    expect_offense(<<~RUBY)
      a.+ foo.bar = 1
       ^ Redundant dot detected.
    RUBY

    expect_correction(<<~RUBY)
      a + (foo.bar = 1)
    RUBY
  end

  it 'wraps a ternary operator rhs in parentheses' do
    expect_offense(<<~RUBY)
      a.+ b ? 1 : 2
       ^ Redundant dot detected.
    RUBY

    expect_correction(<<~RUBY)
      a + (b ? 1 : 2)
    RUBY
  end

  it 'wraps a logical operator rhs in parentheses' do
    expect_offense(<<~RUBY)
      a.== b && c
       ^ Redundant dot detected.
    RUBY

    expect_correction(<<~RUBY)
      a == (b && c)
    RUBY
  end

  it 'wraps a range rhs in parentheses' do
    expect_offense(<<~RUBY)
      a.+ 1..2
       ^ Redundant dot detected.
    RUBY

    expect_correction(<<~RUBY)
      a + (1..2)
    RUBY
  end

  it 'does not wrap a parenthesized `not` rhs in parentheses' do
    expect_offense(<<~RUBY)
      a.+ not(b)
       ^ Redundant dot detected.
    RUBY

    expect_correction(<<~RUBY)
      a + not(b)
    RUBY
  end

  it 'does not wrap a `!` rhs in parentheses' do
    expect_offense(<<~RUBY)
      a.+ !b
       ^ Redundant dot detected.
    RUBY

    expect_correction(<<~RUBY)
      a + !b
    RUBY
  end

  it 'wraps an unparenthesized method call with arguments rhs in parentheses' do
    expect_offense(<<~RUBY)
      a.+ foo bar
       ^ Redundant dot detected.
    RUBY

    expect_correction(<<~RUBY)
      a + (foo bar)
    RUBY
  end

  it 'does not wrap a parenthesized method call rhs in parentheses' do
    expect_offense(<<~RUBY)
      a.+ foo(bar)
       ^ Redundant dot detected.
    RUBY

    expect_correction(<<~RUBY)
      a + foo(bar)
    RUBY
  end

  it 'does not wrap an indexed call rhs in parentheses' do
    expect_offense(<<~RUBY)
      a.+ foo[bar]
       ^ Redundant dot detected.
    RUBY

    expect_correction(<<~RUBY)
      a + foo[bar]
    RUBY
  end

  it 'wraps an unparenthesized `defined?` rhs in parentheses' do
    expect_offense(<<~RUBY)
      a.+ defined? x
       ^ Redundant dot detected.
    RUBY

    expect_correction(<<~RUBY)
      a + (defined? x)
    RUBY
  end

  it 'does not wrap an already parenthesized rhs in extra parentheses' do
    expect_offense(<<~RUBY)
      2.* (3 + 4)
       ^ Redundant dot detected.
    RUBY

    expect_correction(<<~RUBY)
      2 * (3 + 4)
    RUBY
  end

  it 'preserves rhs parentheses in a chained safe navigation call when needed for precedence' do
    expect_offense(<<~RUBY)
      foo.*(bar + baz)&.to_s
         ^ Redundant dot detected.
    RUBY

    expect_correction(<<~RUBY)
      (foo * (bar + baz))&.to_s
    RUBY
  end
end
