# frozen_string_literal: true

RSpec.describe RuboCop::Cop::Lint::AmbiguousOperatorPrecedence, :config do
  it 'does not register an offense when there is only one operator in the expression' do
    expect_no_offenses(<<~RUBY)
      a + b
    RUBY
  end

  it 'does not register an offense when all operators in the expression have the same precedence' do
    expect_no_offenses(<<~RUBY)
      a + b + c
      a * b / c % d
      a && b && c
    RUBY
  end

  it 'does not register an offense for an operator method called with a dot' do
    expect_no_offenses(<<~RUBY)
      1 + CONST.*
      CONST.* + 1
      1.+(x * 2)
    RUBY
  end

  it 'does not register an offense when expressions are wrapped in parentheses by precedence' do
    expect_no_offenses(<<~RUBY)
      a + (b * c)
      (a ** b) + c
    RUBY
  end

  it 'does not register an offense when expressions are wrapped in parentheses by reverse precedence' do
    expect_no_offenses(<<~RUBY)
      (a + b) * c
      a ** (b + c)
    RUBY
  end

  it 'does not register an offense when boolean expressions are wrapped in parens' do
    expect_no_offenses(<<~RUBY)
      (a && b) || c
      a || (b & c)
    RUBY
  end

  it 'registers an offense when an expression with mixed precedence has no parens' do
    expect_offense(<<~RUBY)
      a + b * c
          ^^^^^ Wrap expressions with varying precedence with parentheses to avoid ambiguity.
    RUBY

    expect_correction(<<~RUBY)
      a + (b * c)
    RUBY
  end

  it 'registers an offense when an expression with mixed boolean operators has no parens' do
    expect_offense(<<~RUBY)
      a && b || c
      ^^^^^^ Wrap expressions with varying precedence with parentheses to avoid ambiguity.
      a || b && c
           ^^^^^^ Wrap expressions with varying precedence with parentheses to avoid ambiguity.
    RUBY

    expect_correction(<<~RUBY)
      (a && b) || c
      a || (b && c)
    RUBY
  end

  it 'registers an offense for expressions containing booleans and operators' do
    expect_offense(<<~RUBY)
      a && b * c
           ^^^^^ Wrap expressions with varying precedence with parentheses to avoid ambiguity.
      a * b && c
      ^^^^^ Wrap expressions with varying precedence with parentheses to avoid ambiguity.
    RUBY

    expect_correction(<<~RUBY)
      a && (b * c)
      (a * b) && c
    RUBY
  end

  it 'registers an offense when the entire expression is wrapped in parentheses' do
    expect_offense(<<~RUBY)
      (a + b * c ** d)
               ^^^^^^ Wrap expressions with varying precedence with parentheses to avoid ambiguity.
           ^^^^^^^^^^ Wrap expressions with varying precedence with parentheses to avoid ambiguity.
    RUBY

    expect_correction(<<~RUBY)
      (a + (b * (c ** d)))
    RUBY
  end

  it 'corrects a super long expression in precedence order' do
    expect_offense(<<~RUBY)
      a ** b * c / d % e + f - g << h >> i & j | k ^ l && m || n
      ^^^^^^ Wrap expressions [...]
      ^^^^^^^^^^^^^^^^^^ Wrap expressions [...]
      ^^^^^^^^^^^^^^^^^^^^^^^^^^ Wrap expressions [...]
      ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Wrap expressions [...]
      ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Wrap expressions [...]
      ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Wrap expressions [...]
      ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Wrap expressions [...]
    RUBY

    expect_correction(<<~RUBY)
      (((((((a ** b) * c / d % e) + f - g) << h >> i) & j) | k ^ l) && m) || n
    RUBY
  end

  it 'corrects a super long expression in reverse precedence order' do
    expect_offense(<<~RUBY)
      a || b && c | d ^ e & f << g >> h + i - j * k / l % n ** m
                                                          ^^^^^^ Wrap expressions [...]
                                              ^^^^^^^^^^^^^^^^^^ Wrap expressions [...]
                                      ^^^^^^^^^^^^^^^^^^^^^^^^^^ Wrap expressions [...]
                            ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Wrap expressions [...]
                        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Wrap expressions [...]
                ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Wrap expressions [...]
           ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Wrap expressions [...]
    RUBY

    expect_correction(<<~RUBY)
      a || (b && (c | d ^ (e & (f << g >> (h + i - (j * k / l % (n ** m)))))))
    RUBY
  end

  it 'allows an operator with `and`' do
    expect_no_offenses(<<~RUBY)
      array << i and return
    RUBY
  end

  it 'allows an operator with `or`' do
    expect_no_offenses(<<~RUBY)
      array << i or return
    RUBY
  end

  context 'when `AllowArithmeticPrecedence` is false' do
    let(:cop_config) { { 'AllowArithmeticPrecedence' => false } }

    it 'registers an offense for mixed arithmetic operators' do
      expect_offense(<<~RUBY)
        2 * n + 1
        ^^^^^ Wrap expressions with varying precedence with parentheses to avoid ambiguity.
        a - b / c
            ^^^^^ Wrap expressions with varying precedence with parentheses to avoid ambiguity.
        a % b ** c
            ^^^^^^ Wrap expressions with varying precedence with parentheses to avoid ambiguity.
      RUBY

      expect_correction(<<~RUBY)
        (2 * n) + 1
        a - (b / c)
        a % (b ** c)
      RUBY
    end

    it 'registers an offense for arithmetic with unary operands' do
      expect_offense(<<~RUBY)
        a + -b * c
            ^^^^^^ Wrap expressions with varying precedence with parentheses to avoid ambiguity.
        a ** -b + c
        ^^^^^^^ Wrap expressions with varying precedence with parentheses to avoid ambiguity.
      RUBY

      expect_correction(<<~RUBY)
        a + (-b * c)
        (a ** -b) + c
      RUBY
    end
  end

  context 'when `AllowArithmeticPrecedence` is true' do
    let(:cop_config) { { 'AllowArithmeticPrecedence' => true } }

    it 'does not register an offense for mixed arithmetic operators' do
      expect_no_offenses(<<~RUBY)
        2 * n + 1
        a + b * c
        a - b / c
        a % b ** c
        a ** b * c / d % e + f - g
        31 * 24 + 10 * 10
      RUBY
    end

    it 'does not register an offense for arithmetic with unary operands' do
      expect_no_offenses(<<~RUBY)
        a + -b * c
        a ** -b + c
      RUBY
    end

    it 'registers an offense when an operand is a string or an array literal' do
      expect_offense(<<~'RUBY')
        '%d-%d' % a + b
        ^^^^^^^^^^^ Wrap expressions with varying precedence with parentheses to avoid ambiguity.
        a + "#{b}" * 3
            ^^^^^^^^^^ Wrap expressions with varying precedence with parentheses to avoid ambiguity.
        a + [b] * 3
            ^^^^^^^ Wrap expressions with varying precedence with parentheses to avoid ambiguity.
      RUBY

      expect_correction(<<~'RUBY')
        ('%d-%d' % a) + b
        a + ("#{b}" * 3)
        a + ([b] * 3)
      RUBY
    end

    it 'does not register an offense for arithmetic nested in a method call or a parenthesized group' do
      expect_no_offenses(<<~RUBY)
        foo(a + b * c) || bar
        (a + b * c) << d
        a << [b + c * d]
      RUBY
    end

    it 'registers an offense for mixed boolean operators' do
      expect_offense(<<~RUBY)
        a && b || c
        ^^^^^^ Wrap expressions with varying precedence with parentheses to avoid ambiguity.
      RUBY

      expect_correction(<<~RUBY)
        (a && b) || c
      RUBY
    end

    it 'registers an offense for arithmetic mixed with boolean operators' do
      expect_offense(<<~RUBY)
        a && b * c
             ^^^^^ Wrap expressions with varying precedence with parentheses to avoid ambiguity.
        a + b || c
        ^^^^^ Wrap expressions with varying precedence with parentheses to avoid ambiguity.
      RUBY

      expect_correction(<<~RUBY)
        a && (b * c)
        (a + b) || c
      RUBY
    end

    it 'registers an offense for arithmetic mixed with shift operators' do
      expect_offense(<<~RUBY)
        a << b + c
             ^^^^^ Wrap expressions with varying precedence with parentheses to avoid ambiguity.
        a ** b >> c
        ^^^^^^ Wrap expressions with varying precedence with parentheses to avoid ambiguity.
      RUBY

      expect_correction(<<~RUBY)
        a << (b + c)
        (a ** b) >> c
      RUBY
    end

    it 'registers an offense for arithmetic mixed with bitwise operators' do
      expect_offense(<<~RUBY)
        a & b * c
            ^^^^^ Wrap expressions with varying precedence with parentheses to avoid ambiguity.
        a - b | c
        ^^^^^ Wrap expressions with varying precedence with parentheses to avoid ambiguity.
        a % b ^ c
        ^^^^^ Wrap expressions with varying precedence with parentheses to avoid ambiguity.
      RUBY

      expect_correction(<<~RUBY)
        a & (b * c)
        (a - b) | c
        (a % b) ^ c
      RUBY
    end

    it 'registers an offense for shift mixed with bitwise operators' do
      expect_offense(<<~RUBY)
        a & b << c
            ^^^^^^ Wrap expressions with varying precedence with parentheses to avoid ambiguity.
      RUBY

      expect_correction(<<~RUBY)
        a & (b << c)
      RUBY
    end

    it 'wraps the arithmetic part as a whole when it is an operand of another operator' do
      expect_offense(<<~RUBY)
        a + b * c << d
        ^^^^^^^^^ Wrap expressions with varying precedence with parentheses to avoid ambiguity.
        a || b + c ** d
             ^^^^^^^^^^ Wrap expressions with varying precedence with parentheses to avoid ambiguity.
      RUBY

      expect_correction(<<~RUBY)
        (a + b * c) << d
        a || (b + c ** d)
      RUBY
    end

    it 'keeps the non-arithmetic offenses of a long expression' do
      expect_offense(<<~RUBY)
        a ** b * c / d % e + f - g << h >> i & j | k ^ l && m || n
        ^^^^^^^^^^^^^^^^^^^^^^^^^^ Wrap expressions [...]
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Wrap expressions [...]
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Wrap expressions [...]
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Wrap expressions [...]
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Wrap expressions [...]
      RUBY

      expect_correction(<<~RUBY)
        (((((a ** b * c / d % e + f - g) << h >> i) & j) | k ^ l) && m) || n
      RUBY
    end
  end
end
