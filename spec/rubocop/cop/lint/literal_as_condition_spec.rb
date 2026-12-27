# frozen_string_literal: true

RSpec.describe RuboCop::Cop::Lint::LiteralAsCondition, :config do
  %w(1 2.0 [1] {} :sym :"#{a}").each do |lit|
    it "registers an offense for truthy literal #{lit} in if" do
      expect_offense(<<~RUBY, lit: lit)
        if %{lit}
           ^{lit} Literal `#{lit}` appeared as a condition.
          top
        end
      RUBY

      expect_correction(<<~RUBY)
        top
      RUBY
    end

    it "registers an offense for truthy literal #{lit} in if-else" do
      expect_offense(<<~RUBY, lit: lit)
        if %{lit}
           ^{lit} Literal `#{lit}` appeared as a condition.
          top
        else
          foo
        end
      RUBY

      expect_correction(<<~RUBY)
        top
      RUBY
    end

    it "does not register an offense for truthy literal #{lit} in if with an empty body and an else branch" do
      expect_no_offenses(<<~RUBY)
        if #{lit}
        else
          foo
        end
      RUBY
    end

    it "does not register an offense for truthy literal #{lit} in if with an empty body and an elsif branch" do
      expect_no_offenses(<<~RUBY)
        if #{lit}
        elsif condition
          foo
        end
      RUBY
    end

    it "registers an offense for truthy literal #{lit} in if-elsif" do
      expect_offense(<<~RUBY, lit: lit)
        if condition
          top
        elsif %{lit}
              ^{lit} Literal `#{lit}` appeared as a condition.
          foo
        end
      RUBY

      expect_correction(<<~RUBY)
        if condition
          top
        else
          foo
        end
      RUBY
    end

    it "does not register an offense for truthy literal #{lit} in elsif with an empty body" do
      expect_no_offenses(<<~RUBY)
        if condition
          top
        elsif #{lit}
        end
      RUBY
    end

    it 'registers offenses for truthy literals in both the branches in `if`' do
      expect_offense(<<~RUBY, lit: lit)
        if %{lit}
           ^{lit} Literal `#{lit}` appeared as a condition.
          x = 1
        elsif %{lit}
              ^{lit} Literal `#{lit}` appeared as a condition.
          x = 2
        end
      RUBY

      expect_correction(<<~RUBY)
        x = 1
      RUBY
    end

    it "registers an offense for truthy literal #{lit} in if-elsif-else" do
      expect_offense(<<~RUBY, lit: lit)
        if condition
          top
        elsif %{lit}
              ^{lit} Literal `#{lit}` appeared as a condition.
          foo
        else
          bar
        end
      RUBY

      expect_correction(<<~RUBY)
        if condition
          top
        else
          foo
        end
      RUBY
    end

    it "registers an offense for truthy literal #{lit} in if-elsif-else and preserves comments" do
      expect_offense(<<~RUBY, lit: lit)
        if condition
          top # comment 1
        elsif %{lit}
              ^{lit} Literal `#{lit}` appeared as a condition.
          foo # comment 2
        else
          bar
        end
      RUBY

      expect_correction(<<~RUBY)
        if condition
          top # comment 1
        else
          foo # comment 2
        end
      RUBY
    end

    it "registers an offense for truthy literal #{lit} in modifier if" do
      expect_offense(<<~RUBY, lit: lit)
        top if %{lit}
               ^{lit} Literal `#{lit}` appeared as a condition.
      RUBY

      expect_correction(<<~RUBY)
        top
      RUBY
    end

    it "registers an offense for truthy literal #{lit} in ternary" do
      expect_offense(<<~RUBY, lit: lit)
        %{lit} ? top : bar
        ^{lit} Literal `#{lit}` appeared as a condition.
      RUBY

      expect_correction(<<~RUBY)
        top
      RUBY
    end

    it "registers an offense for truthy literal #{lit} in unless" do
      expect_offense(<<~RUBY, lit: lit)
        unless %{lit}
               ^{lit} Literal `#{lit}` appeared as a condition.
          top
        end
      RUBY

      expect_correction(<<~RUBY)

      RUBY
    end

    it "does not register an offense for truthy literal #{lit} in unless with an empty else branch" do
      expect_no_offenses(<<~RUBY)
        unless #{lit}
          top
        else
        end
      RUBY
    end

    it "registers an offense for truthy literal #{lit} in modifier unless" do
      expect_offense(<<~RUBY, lit: lit)
        top unless %{lit}
                   ^{lit} Literal `#{lit}` appeared as a condition.
      RUBY

      expect_correction(<<~RUBY)

      RUBY
    end

    it "registers an offense for truthy literal #{lit} in while" do
      expect_offense(<<~RUBY, lit: lit)
        while %{lit}
              ^{lit} Literal `#{lit}` appeared as a condition.
          top
        end
      RUBY

      expect_correction(<<~RUBY)
        while true
          top
        end
      RUBY
    end

    it "registers an offense for truthy literal #{lit} in post-loop while" do
      expect_offense(<<~RUBY, lit: lit)
        begin
          top
        end while %{lit}
                  ^{lit} Literal `#{lit}` appeared as a condition.
      RUBY

      expect_correction(<<~RUBY)
        begin
          top
        end while true
      RUBY
    end

    it "registers an offense for truthy literal #{lit} in post-loop while when the body contains the same literal" do
      expect_offense(<<~RUBY, lit: lit)
        begin
          top(%{lit})
        end while %{lit}
                  ^{lit} Literal `#{lit}` appeared as a condition.
      RUBY

      expect_correction(<<~RUBY)
        begin
          top(#{lit})
        end while true
      RUBY
    end

    it "registers an offense for truthy literal #{lit} in until" do
      expect_offense(<<~RUBY, lit: lit)
        until %{lit}
              ^{lit} Literal `#{lit}` appeared as a condition.
          top
        end
      RUBY

      expect_correction(<<~RUBY)

      RUBY
    end

    it "registers an offense for truthy literal #{lit} in post-loop until" do
      expect_offense(<<~RUBY, lit: lit)
        begin
          top
        end until %{lit}
                  ^{lit} Literal `#{lit}` appeared as a condition.
      RUBY

      expect_correction(<<~RUBY)
        top
      RUBY
    end

    it "registers an offense for literal #{lit} in case" do
      expect_offense(<<~RUBY, lit: lit)
        case %{lit}
             ^{lit} Literal `#{lit}` appeared as a condition.
        when x then top
        end
      RUBY

      expect_no_corrections
    end

    it "registers an offense for literal #{lit} in a when " \
       'of a case without anything after case keyword' do
      expect_offense(<<~RUBY, lit: lit)
        case
        when %{lit} then top
             ^{lit} Literal `#{lit}` appeared as a condition.
        end
      RUBY

      expect_no_corrections
    end

    it "accepts literal #{lit} in a when of a case with something after case keyword" do
      expect_no_offenses(<<~RUBY)
        case x
        when #{lit} then top
        end
      RUBY
    end

    context '>= Ruby 2.7', :ruby27 do
      it "accepts an offense for literal #{lit} in case match with a match var" do
        expect_no_offenses(<<~RUBY)
          case %{lit}
          in x then top
          end
        RUBY
      end

      it "registers an offense for literal #{lit} in case match without a match var" do
        expect_offense(<<~RUBY, lit: lit)
          case %{lit}
               ^{lit} Literal `#{lit}` appeared as a condition.
          in CONST then top
          end
        RUBY

        expect_no_corrections
      end

      it "accepts literal #{lit} in a when of a case match" do
        expect_no_offenses(<<~RUBY)
          case x
          in #{lit} then top
          end
        RUBY
      end
    end

    it "registers an offense for truthy literal #{lit} on the lhs of &&" do
      expect_offense(<<~RUBY, lit: lit)
        if %{lit} && x
           ^{lit} Literal `#{lit}` appeared as a condition.
          top
        end
      RUBY

      expect_correction(<<~RUBY)
        if x
          top
        end
      RUBY
    end

    it "registers an offense for truthy literal #{lit} on the lhs of && with a truthy literal rhs" do
      expect_offense(<<~RUBY, lit: lit)
        if %{lit} && true
           ^{lit} Literal `#{lit}` appeared as a condition.
          top
        end
      RUBY

      expect_correction(<<~RUBY)
        top
      RUBY
    end

    it "does not register an offense for truthy literal #{lit} on the rhs of &&" do
      expect_no_offenses(<<~RUBY)
        if x && %{lit}
          top
        end
      RUBY
    end

    it "registers an offense for truthy literal #{lit} in complex cond" do
      expect_offense(<<~RUBY, lit: lit)
        if x && !(%{lit} && a) && y && z
                  ^{lit} Literal `#{lit}` appeared as a condition.
          top
        end
      RUBY

      expect_correction(<<~RUBY)
        if x && !(a) && y && z
          top
        end
      RUBY
    end

    it "registers an offense for literal #{lit} in !" do
      expect_offense(<<~RUBY, lit: lit)
        if !%{lit}
            ^{lit} Literal `#{lit}` appeared as a condition.
          top
        end
      RUBY

      expect_no_corrections
    end

    it "accepts literal #{lit} if it's not an and/or operand" do
      expect_no_offenses(<<~RUBY)
        if test(#{lit})
          top
        end
      RUBY
    end

    it "accepts literal #{lit} in non-toplevel and/or as an `if` condition" do
      expect_no_offenses(<<~RUBY)
        if (a || #{lit}).something
          top
        end
      RUBY
    end

    it "accepts literal #{lit} in non-toplevel and/or as a `case` condition" do
      expect_no_offenses(<<~RUBY)
        case a || #{lit}
        when b
          top
        end
      RUBY
    end

    it "registers an offense for `!#{lit}`" do
      expect_offense(<<~RUBY, lit: lit)
        !%{lit}
         ^{lit} Literal `#{lit}` appeared as a condition.
      RUBY

      expect_no_corrections
    end

    it "registers an offense for `not #{lit}`" do
      expect_offense(<<~RUBY, lit: lit)
        not(%{lit})
            ^{lit} Literal `#{lit}` appeared as a condition.
      RUBY

      expect_no_corrections
    end
  end

  it 'accepts array literal in case, if it has non-literal elements' do
    expect_no_offenses(<<~RUBY)
      case [1, 2, x]
      when [1, 2, 5] then top
      end
    RUBY
  end

  it 'accepts array literal in case, if it has nested non-literal element' do
    expect_no_offenses(<<~RUBY)
      case [1, 2, [x, 1]]
      when [1, 2, 5] then top
      end
    RUBY
  end

  it 'registers an offense for case with a primitive array condition' do
    expect_offense(<<~RUBY)
      case [1, 2, [3, 4]]
           ^^^^^^^^^^^^^^ Literal `[1, 2, [3, 4]]` appeared as a condition.
      when [1, 2, 5] then top
      end
    RUBY

    expect_no_corrections
  end

  it 'accepts dstr literal in case' do
    expect_no_offenses(<<~'RUBY')
      case "#{x}"
      when [1, 2, 5] then top
      end
    RUBY
  end

  context '>= Ruby 2.7', :ruby27 do
    it 'accepts array literal in case match, if it has non-literal elements' do
      expect_no_offenses(<<~RUBY)
        case [1, 2, x]
        in [1, 2, 5] then top
        end
      RUBY
    end

    it 'accepts array literal in case match, if it has nested non-literal element' do
      expect_no_offenses(<<~RUBY)
        case [1, 2, [x, 1]]
        in [1, 2, 5] then top
        end
      RUBY
    end

    it 'registers an offense for case match with a primitive array condition' do
      expect_offense(<<~RUBY)
        case [1, 2, [3, 4]]
             ^^^^^^^^^^^^^^ Literal `[1, 2, [3, 4]]` appeared as a condition.
        in [1, 2, 5] then top
        end
      RUBY

      expect_no_corrections
    end

    it 'accepts an offense for case match with a match var' do
      expect_no_offenses(<<~RUBY)
        case { a: 1, b: 2, c: 3 }
        in a: Integer => m
        end
      RUBY
    end

    it 'accepts dstr literal in case match' do
      expect_no_offenses(<<~'RUBY')
        case "#{x}"
        in [1, 2, 5] then top
        end
      RUBY
    end
  end

  it 'accepts `true` literal in `while`' do
    expect_no_offenses(<<~RUBY)
      while true
        break if condition
      end
    RUBY
  end

  it 'accepts `true` literal in post-loop `while`' do
    expect_no_offenses(<<~RUBY)
      begin
        break if condition
      end while true
    RUBY
  end

  it 'accepts `false` literal in `until`' do
    expect_no_offenses(<<~RUBY)
      until false
        break if condition
      end
    RUBY
  end

  it 'accepts `false` literal in post-loop `until`' do
    expect_no_offenses(<<~RUBY)
      begin
        break if condition
      end until false
    RUBY
  end

  %w[nil false].each do |lit|
    it "registers an offense for falsey literal #{lit} in `if`" do
      expect_offense(<<~RUBY, lit: lit)
        if %{lit}
           ^{lit} Literal `#{lit}` appeared as a condition.
          top
        end
      RUBY

      expect_correction(<<~RUBY)

      RUBY
    end

    it "registers an offense for falsey literal #{lit} in if-else" do
      expect_offense(<<~RUBY, lit: lit)
        if %{lit}
           ^{lit} Literal `#{lit}` appeared as a condition.
          top
        else
          foo
        end
      RUBY

      expect_correction(<<~RUBY)
        foo
      RUBY
    end

    it "does not register an offense for falsey literal #{lit} in if with an empty else branch" do
      expect_no_offenses(<<~RUBY)
        if #{lit}
          top
        else
        end
      RUBY
    end

    it "does not register an offense for falsey literal #{lit} in elsif without else" do
      expect_no_offenses(<<~RUBY)
        if condition
          top
        elsif #{lit}
          foo
        end
      RUBY
    end

    it "registers an offense for falsey literal #{lit} in if-elsif" do
      expect_offense(<<~RUBY, lit: lit)
        if %{lit}
           ^{lit} Literal `#{lit}` appeared as a condition.
          top
        elsif condition
          foo
        end
      RUBY

      expect_correction(<<~RUBY)
        if condition
          foo
        end
      RUBY
    end

    it "registers an offense for falsey literal #{lit} in if-elsif-else" do
      expect_offense(<<~RUBY, lit: lit)
        if condition
          top
        elsif %{lit}
              ^{lit} Literal `#{lit}` appeared as a condition.
          foo
        else
          bar
        end
      RUBY

      expect_correction(<<~RUBY)
        if condition
          top
        else
          bar
        end
      RUBY
    end

    it "registers an offense for falsey literal #{lit} in if-elsif-else and preserves comments" do
      expect_offense(<<~RUBY, lit: lit)
        if condition
          top # comment 1
        elsif %{lit}
              ^{lit} Literal `#{lit}` appeared as a condition.
          foo # comment 2
        else
          bar # comment 3
        end
      RUBY

      expect_correction(<<~RUBY)
        if condition
          top # comment 1
        else
          bar # comment 3
        end
      RUBY
    end

    it "registers an offense for falsey literal #{lit} in modifier `if`" do
      expect_offense(<<~RUBY, lit: lit)
        top if %{lit}
               ^{lit} Literal `#{lit}` appeared as a condition.
      RUBY

      expect_correction(<<~RUBY)

      RUBY
    end

    it "registers an offense for falsey literal #{lit} in ternary" do
      expect_offense(<<~RUBY, lit: lit)
        %{lit} ? top : bar
        ^{lit} Literal `#{lit}` appeared as a condition.
      RUBY

      expect_correction(<<~RUBY)
        bar
      RUBY
    end

    it "registers an offense for falsey literal #{lit} in `unless`" do
      expect_offense(<<~RUBY, lit: lit)
        unless %{lit}
               ^{lit} Literal `#{lit}` appeared as a condition.
          top
        end
      RUBY

      expect_correction(<<~RUBY)
        top
      RUBY
    end

    it "does not register an offense for falsey literal #{lit} in unless with an empty body and an else branch" do
      expect_no_offenses(<<~RUBY)
        unless #{lit}
        else
          foo
        end
      RUBY
    end

    it "registers an offense for falsey literal #{lit} in modifier `unless`" do
      expect_offense(<<~RUBY, lit: lit)
        top unless %{lit}
                   ^{lit} Literal `#{lit}` appeared as a condition.
      RUBY

      expect_correction(<<~RUBY)
        top
      RUBY
    end

    it "registers an offense for falsey literal #{lit} in `while`" do
      expect_offense(<<~RUBY, lit: lit)
        while %{lit}
              ^{lit} Literal `#{lit}` appeared as a condition.
          top
        end
      RUBY

      expect_correction(<<~RUBY)

      RUBY
    end

    it "registers an offense for falsey literal #{lit} in post-loop `while`" do
      expect_offense(<<~RUBY, lit: lit)
        begin
          top
        end while %{lit}
                  ^{lit} Literal `#{lit}` appeared as a condition.
      RUBY

      expect_correction(<<~RUBY)
        top
      RUBY
    end

    it "registers an offense for falsey literal #{lit} in complex post-loop `while`" do
      expect_offense(<<~RUBY, lit: lit)
        begin
          top
          foo
        end while %{lit}
                  ^{lit} Literal `#{lit}` appeared as a condition.
      RUBY

      expect_correction(<<~RUBY)
        top
        foo
      RUBY
    end

    it "registers an offense for falsey literal #{lit} in `case`" do
      expect_offense(<<~RUBY, lit: lit)
        case %{lit}
             ^{lit} Literal `#{lit}` appeared as a condition.
        when x
          top
        end
      RUBY
    end

    it "registers an offense for falsey literal #{lit} on the lhs of ||" do
      expect_offense(<<~RUBY, lit: lit)
        if %{lit} || x
           ^{lit} Literal `#{lit}` appeared as a condition.
          top
        end
      RUBY

      expect_correction(<<~RUBY)
        if x
          top
        end
      RUBY
    end
  end

  it 'registers an offense for `nil` literal in `until`' do
    expect_offense(<<~RUBY)
      until nil
            ^^^ Literal `nil` appeared as a condition.
        top
      end
    RUBY

    expect_correction(<<~RUBY)
      until false
        top
      end
    RUBY
  end

  it 'registers an offense for `nil` literal in post-loop `until`' do
    expect_offense(<<~RUBY)
      begin
        top
      end until nil
                ^^^ Literal `nil` appeared as a condition.
    RUBY

    expect_correction(<<~RUBY)
      begin
        top
      end until false
    RUBY
  end

  it 'registers an offense for `nil` literal in post-loop `until` when the body contains `nil`' do
    expect_offense(<<~RUBY)
      begin
        top(nil)
      end until nil
                ^^^ Literal `nil` appeared as a condition.
    RUBY

    expect_correction(<<~RUBY)
      begin
        top(nil)
      end until false
    RUBY
  end

  it 'registers offenses for nested literal conditions inside a post-loop `while` with a truthy literal' do
    expect_offense(<<~RUBY)
      begin
        if 1
           ^ Literal `1` appeared as a condition.
          top
        end
      end while 1
                ^ Literal `1` appeared as a condition.
    RUBY

    expect_correction(<<~RUBY)
      begin
        top
      end while true
    RUBY
  end

  context 'when the surviving branch of an `if` used as a value is not a primary expression' do
    it 'registers an offense and corrects a modifier `if` in a ternary branch with parentheses' do
      expect_offense(<<~RUBY)
        condition ? if false
                       ^^^^^ Literal `false` appeared as a condition.
          foo
        else
          bar if baz
        end : nil
      RUBY

      expect_correction(<<~RUBY)
        condition ? (bar if baz) : nil
      RUBY
    end

    it 'registers an offense and corrects a modifier `if` in an array with parentheses' do
      expect_offense(<<~RUBY)
        [if true
            ^^^^ Literal `true` appeared as a condition.
          foo if bar
        end]
      RUBY

      expect_correction(<<~RUBY)
        [(foo if bar)]
      RUBY
    end

    it 'registers an offense and corrects multiple statements in an assignment with parentheses' do
      expect_offense(<<~RUBY)
        x = if true
               ^^^^ Literal `true` appeared as a condition.
          foo
          bar
        end
      RUBY

      expect_correction(<<~RUBY)
        x = (foo
          bar)
      RUBY
    end

    it 'registers an offense and corrects a method call without parentheses in a hash value with parentheses' do
      expect_offense(<<~RUBY)
        { key: if true
                  ^^^^ Literal `true` appeared as a condition.
          do_something foo
        end }
      RUBY

      expect_correction(<<~RUBY)
        { key: (do_something foo) }
      RUBY
    end

    it 'registers an offense and corrects a modifier `if` in an endless method with parentheses', :ruby30 do
      expect_offense(<<~RUBY)
        def foo = if true
                     ^^^^ Literal `true` appeared as a condition.
          bar if baz
        end
      RUBY

      expect_correction(<<~RUBY)
        def foo = (bar if baz)
      RUBY
    end

    it 'registers an offense and corrects a modifier `if` in a method body without parentheses' do
      expect_offense(<<~RUBY)
        def foo
          if true
             ^^^^ Literal `true` appeared as a condition.
            bar if baz
          end
        end
      RUBY

      expect_correction(<<~RUBY)
        def foo
          bar if baz
        end
      RUBY
    end

    it 'registers an offense and corrects a modifier `if` in a branch of an `if` without parentheses' do
      expect_offense(<<~RUBY)
        if condition
          if true
             ^^^^ Literal `true` appeared as a condition.
            bar if baz
          end
        end
      RUBY

      expect_correction(<<~RUBY)
        if condition
          bar if baz
        end
      RUBY
    end

    it 'registers an offense and corrects a multiple assignment in an assignment with parentheses' do
      expect_offense(<<~RUBY)
        x = if true
               ^^^^ Literal `true` appeared as a condition.
          a, b = c
        end
      RUBY

      expect_correction(<<~RUBY)
        x = (a, b = c)
      RUBY
    end

    it 'registers an offense and corrects a method call without parentheses with a `do` block in an array with parentheses' do
      expect_offense(<<~RUBY)
        [if true
            ^^^^ Literal `true` appeared as a condition.
          do_something foo do
          end
        end]
      RUBY

      expect_correction(<<~RUBY)
        [(do_something foo do
          end)]
      RUBY
    end

    it 'registers an offense and corrects an assignment of a method call without parentheses in an array with parentheses' do
      expect_offense(<<~RUBY)
        [if true
            ^^^^ Literal `true` appeared as a condition.
          x = do_something foo
        end]
      RUBY

      expect_correction(<<~RUBY)
        [(x = do_something foo)]
      RUBY
    end

    it 'registers an offense and corrects a binary operation as a receiver with parentheses' do
      expect_offense(<<~RUBY)
        x = if true
               ^^^^ Literal `true` appeared as a condition.
          a + b
        end.to_s
      RUBY

      expect_correction(<<~RUBY)
        x = (a + b).to_s
      RUBY
    end

    it 'registers an offense and corrects a logical operation as an operand with parentheses' do
      expect_offense(<<~RUBY)
        x = 1 + if true then a || b end
                   ^^^^ Literal `true` appeared as a condition.
      RUBY

      expect_correction(<<~RUBY)
        x = 1 + (a || b)
      RUBY
    end

    it 'registers an offense and corrects a negative number as an operand with parentheses' do
      expect_offense(<<~RUBY)
        x = if true then -2 end ** 2
               ^^^^ Literal `true` appeared as a condition.
      RUBY

      expect_correction(<<~RUBY)
        x = (-2) ** 2
      RUBY
    end

    it 'registers an offense and corrects a method call with parentheses as a receiver without parentheses' do
      expect_offense(<<~RUBY)
        x = if true
               ^^^^ Literal `true` appeared as a condition.
          foo(bar)
        end.to_s
      RUBY

      expect_correction(<<~RUBY)
        x = foo(bar).to_s
      RUBY
    end
  end

  context 'when an `if` without a surviving branch is used as a value' do
    it 'registers an offense and corrects to `nil` for an assignment' do
      expect_offense(<<~RUBY)
        foo.bar =
          if true
             ^^^^ Literal `true` appeared as a condition.
          end
      RUBY

      expect_correction(<<~RUBY)
        foo.bar =
          nil
      RUBY
    end

    it 'registers an offense and corrects to `nil` for a falsey literal' do
      expect_offense(<<~RUBY)
        x = if false
               ^^^^^ Literal `false` appeared as a condition.
          foo
        end
      RUBY

      expect_correction(<<~RUBY)
        x = nil
      RUBY
    end

    it 'registers an offense and corrects to `nil` in a ternary branch' do
      expect_offense(<<~RUBY)
        cond ? if true
                  ^^^^ Literal `true` appeared as a condition.
        end : bar
      RUBY

      expect_correction(<<~RUBY)
        cond ? nil : bar
      RUBY
    end

    it 'registers an offense and corrects to `nil` in a modifier body' do
      expect_offense(<<~RUBY)
        if true
           ^^^^ Literal `true` appeared as a condition.
        end while cond
      RUBY

      expect_correction(<<~RUBY)
        nil while cond
      RUBY
    end

    it 'registers an offense and corrects to `nil` for a `while` loop that never runs' do
      expect_offense(<<~RUBY)
        foo(while false
                  ^^^^^ Literal `false` appeared as a condition.
        end, bar)
      RUBY

      expect_correction(<<~RUBY)
        foo(nil, bar)
      RUBY
    end

    it 'registers an offense and corrects to `nil` for an `until` loop that never runs' do
      expect_offense(<<~RUBY)
        x = until true
                  ^^^^ Literal `true` appeared as a condition.
        end
      RUBY

      expect_correction(<<~RUBY)
        x = nil
      RUBY
    end
  end

  context 'when a post-loop that runs once uses loop control keywords' do
    it 'registers an offense but does not autocorrect `redo` and `break` in `while`' do
      expect_offense(<<~RUBY)
        begin
          redo if foo
          break
        end while nil
                  ^^^ Literal `nil` appeared as a condition.
      RUBY

      expect_no_corrections
    end

    it 'registers an offense but does not autocorrect `next` in `until`' do
      expect_offense(<<~RUBY)
        begin
          next if foo
          bar
        end until true
                  ^^^^ Literal `true` appeared as a condition.
      RUBY

      expect_no_corrections
    end

    it 'registers an offense and corrects when the keyword belongs to an inner block' do
      expect_offense(<<~RUBY)
        begin
          items.each { |item| next if item }
        end while false
                  ^^^^^ Literal `false` appeared as a condition.
      RUBY

      expect_correction(<<~RUBY)
        items.each { |item| next if item }
      RUBY
    end
  end

  context 'when a literal condition is nested in a node that is corrected' do
    it 'registers offenses and corrects a falsey literal in `||` of the `elsif` condition' do
      expect_offense(<<~RUBY)
        if false
           ^^^^^ Literal `false` appeared as a condition.
          foo
        elsif nil || bar
              ^^^ Literal `nil` appeared as a condition.
          baz
        end
      RUBY

      expect_correction(<<~RUBY)
        if bar
          baz
        end
      RUBY
    end

    it 'registers offenses and corrects a truthy literal in `&&` of the `else` branch' do
      expect_offense(<<~RUBY)
        if false
           ^^^^^ Literal `false` appeared as a condition.
          foo
        else
          bar if baz && (true && qux)
                         ^^^^ Literal `true` appeared as a condition.
        end
      RUBY

      expect_correction(<<~RUBY)
        bar if baz && (qux)
      RUBY
    end

    it 'registers offenses and corrects a literal `while` condition in the `else` branch' do
      expect_offense(<<~RUBY)
        if false
           ^^^^^ Literal `false` appeared as a condition.
          foo
        else
          while 1
                ^ Literal `1` appeared as a condition.
            bar
          end
        end
      RUBY

      expect_correction(<<~RUBY)
        while true
            bar
          end
      RUBY
    end

    it 'registers offenses and corrects a literal `if` condition in a removed `while`' do
      expect_offense(<<~RUBY)
        while false
              ^^^^^ Literal `false` appeared as a condition.
          foo if true
                 ^^^^ Literal `true` appeared as a condition.
        end
      RUBY

      expect_correction(<<~RUBY)

      RUBY
    end
  end

  context 'void value expressions after autocorrect' do
    it 'registers an offense but does not autocorrect when `return` is used after `&&`' do
      expect_offense(<<~RUBY)
        def foo
          puts 123 && return if bar?
               ^^^ Literal `123` appeared as a condition.
        end
      RUBY

      expect_no_corrections
    end

    it 'registers an offense but does not autocorrect when `return` is used after `||`' do
      expect_offense(<<~RUBY)
        def foo
          puts nil || return if bar?
               ^^^ Literal `nil` appeared as a condition.
        end
      RUBY

      expect_no_corrections
    end

    it 'registers an offense but does not autocorrect when a parenthesized `return` is used after `||`' do
      expect_offense(<<~RUBY)
        def clone(opts = nil || (return self))
                         ^^^ Literal `nil` appeared as a condition.
          super
        end
      RUBY

      expect_no_corrections
    end

    it 'registers an offense but does not autocorrect when a parenthesized `return` is used after `&&`' do
      expect_offense(<<~RUBY)
        def foo(opts = 123 && (foo; return self))
                       ^^^ Literal `123` appeared as a condition.
          super
        end
      RUBY

      expect_no_corrections
    end

    it 'registers an offense but does not autocorrect when inside `if` and `return` is used after `&&`' do
      expect_offense(<<~RUBY)
        def foo
          baz? if 123 && return
                  ^^^ Literal `123` appeared as a condition.
        end
      RUBY

      expect_no_corrections
    end

    it 'registers an offense but does not autocorrect when `break` is used after `&&`' do
      expect_offense(<<~RUBY)
        def foo
          bar do
            puts 123 && break if baz?
                 ^^^ Literal `123` appeared as a condition.
          end
        end
      RUBY

      expect_no_corrections
    end

    it 'registers an offense but does not autocorrect when `next` is used after `&&`' do
      expect_offense(<<~RUBY)
        def foo
          bar do
            puts 123 && next if baz?
                 ^^^ Literal `123` appeared as a condition.
          end
        end
      RUBY

      expect_no_corrections
    end

    it 'registers an offense but does not autocorrect when the `return` branch is a method receiver' do
      expect_offense(<<~RUBY)
        def foo
          (return if true).bar
                     ^^^^ Literal `true` appeared as a condition.
        end
      RUBY

      expect_no_corrections
    end

    it 'registers an offense but does not autocorrect when the `return` branch is an assigned value' do
      expect_offense(<<~RUBY)
        def foo
          x = begin
            return if true
                      ^^^^ Literal `true` appeared as a condition.
          end
        end
      RUBY

      expect_no_corrections
    end

    it 'registers an offense but does not autocorrect when the `return` branch is the body of an `ensure` used as a value' do
      expect_offense(<<~RUBY)
        def foo
          x = begin
            return if true
                      ^^^^ Literal `true` appeared as a condition.
          ensure
            bar
          end
        end
      RUBY

      expect_no_corrections
    end

    it 'registers an offense but does not autocorrect when the `return` branch is the `ensure` branch used as a value' do
      expect_offense(<<~RUBY)
        def foo
          x = begin
            bar
          ensure
            return if true
                      ^^^^ Literal `true` appeared as a condition.
          end
        end
      RUBY

      expect_no_corrections
    end

    it 'registers an offense but does not autocorrect when the `return` branch is the left-hand side of `&&`' do
      expect_offense(<<~RUBY)
        def foo
          (return if true) && bar
                     ^^^^ Literal `true` appeared as a condition.
        end
      RUBY

      expect_no_corrections
    end

    it 'registers an offense and corrects when the `return` branch is the right-hand side of `&&`' do
      expect_offense(<<~RUBY)
        def foo
          bar && (return if true)
                            ^^^^ Literal `true` appeared as a condition.
        end
      RUBY

      expect_correction(<<~RUBY)
        def foo
          bar && (return)
        end
      RUBY
    end

    it 'registers an offense and corrects when the `return` branch is the body of `for`' do
      expect_offense(<<~RUBY)
        def foo
          for x in bar
            return if true
                      ^^^^ Literal `true` appeared as a condition.
          end
        end
      RUBY

      expect_correction(<<~RUBY)
        def foo
          for x in bar
            return
          end
        end
      RUBY
    end

    it 'registers an offense and corrects when the `return` branch is the body of a `begin`-`end while` loop' do
      expect_offense(<<~RUBY)
        def foo
          begin
            return if true
                      ^^^^ Literal `true` appeared as a condition.
          end while bar
        end
      RUBY

      expect_correction(<<~RUBY)
        def foo
          begin
            return
          end while bar
        end
      RUBY
    end

    it 'registers an offense and corrects when the `return` branch is the body of a `begin`-`end until` loop' do
      expect_offense(<<~RUBY)
        def foo
          begin
            return if true
                      ^^^^ Literal `true` appeared as a condition.
          end until bar
        end
      RUBY

      expect_correction(<<~RUBY)
        def foo
          begin
            return
          end until bar
        end
      RUBY
    end

    it 'registers an offense and corrects when the `return` branch is the last statement of a method' do
      expect_offense(<<~RUBY)
        def foo
          bar
          return if true
                    ^^^^ Literal `true` appeared as a condition.
        end
      RUBY

      expect_correction(<<~RUBY)
        def foo
          bar
          return
        end
      RUBY
    end

    it 'registers an offense and corrects when the `return` branch is in a branch of an `if` used as a value' do
      expect_offense(<<~RUBY)
        def foo
          x = if bar
            return if true
                      ^^^^ Literal `true` appeared as a condition.
          end
        end
      RUBY

      expect_correction(<<~RUBY)
        def foo
          x = if bar
            return
          end
        end
      RUBY
    end

    it 'registers an offense but does not autocorrect when every branch of an `if` used as a value becomes `return`' do
      expect_offense(<<~RUBY)
        def foo
          x = if bar
            return if true
                      ^^^^ Literal `true` appeared as a condition.
          else
            return
          end
        end
      RUBY

      expect_no_corrections
    end

    it 'registers an offense but does not autocorrect when every clause of a `rescue` used as a value becomes `return`' do
      expect_offense(<<~RUBY)
        def foo
          x = begin
            return if true
                      ^^^^ Literal `true` appeared as a condition.
          rescue
            return
          end
        end
      RUBY

      expect_no_corrections
    end

    it 'registers an offense and corrects when the `return` branch is interpolated' do
      expect_offense(<<~'RUBY')
        def foo
          "#{return if true}"
                       ^^^^ Literal `true` appeared as a condition.
        end
      RUBY

      expect_correction(<<~'RUBY')
        def foo
          "#{return}"
        end
      RUBY
    end

    it 'registers an offense when there is no body for `if` node' do
      expect_offense(<<~RUBY)
        if 42
           ^^ Literal `42` appeared as a condition.
        end
      RUBY

      expect_correction(<<~RUBY)

      RUBY
    end
  end
end
