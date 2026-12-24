# frozen_string_literal: true

RSpec.describe RuboCop::Cop::Style::AndOr, :config do
  context 'when style is conditionals' do
    cop_config = { 'EnforcedStyle' => 'conditionals' }

    let(:cop_config) { cop_config }

    { 'and' => '&&', 'or' => '||' }.each do |operator, prefer|
      it "accepts \"#{operator}\" outside of conditional" do
        expect_no_offenses(<<~RUBY)
          x = a + b #{operator} return x
        RUBY
      end

      it "registers an offense for \"#{operator}\" in if condition" do
        expect_offense(<<~RUBY, operator: operator)
          if a %{operator} b
               ^{operator} Use `#{prefer}` instead of `#{operator}`.
            do_something
          end
        RUBY

        expect_correction(<<~RUBY)
          if a #{prefer} b
            do_something
          end
        RUBY
      end

      it "accepts \"#{operator}\" in if body" do
        expect_no_offenses(<<~RUBY)
          if some_condition
            do_something #{operator} return
          end
        RUBY
      end

      it "registers an offense for \"#{operator}\" in while condition" do
        expect_offense(<<~RUBY, operator: operator)
          while a %{operator} b
                  ^{operator} Use `#{prefer}` instead of `#{operator}`.
            do_something
          end
        RUBY

        expect_correction(<<~RUBY)
          while a #{prefer} b
            do_something
          end
        RUBY
      end

      it "accepts \"#{operator}\" in while body" do
        expect_no_offenses(<<~RUBY)
          while some_condition
            do_something #{operator} return
          end
        RUBY
      end

      it "registers an offense for \"#{operator}\" in until condition" do
        expect_offense(<<~RUBY, operator: operator)
          until a %{operator} b
                  ^{operator} Use `#{prefer}` instead of `#{operator}`.
            do_something
          end
        RUBY

        expect_correction(<<~RUBY)
          until a #{prefer} b
            do_something
          end
        RUBY
      end

      it "accepts \"#{operator}\" in until body" do
        expect_no_offenses(<<~RUBY)
          until some_condition
            do_something #{operator} return
          end
        RUBY
      end

      it "registers an offense for \"#{operator}\" in post-while condition" do
        expect_offense(<<~RUBY, operator: operator)
          begin
            do_something
          end while a %{operator} b
                      ^{operator} Use `#{prefer}` instead of `#{operator}`.
        RUBY

        expect_correction(<<~RUBY)
          begin
            do_something
          end while a #{prefer} b
        RUBY
      end

      it "accepts \"#{operator}\" in post-while body" do
        expect_no_offenses(<<~RUBY)
          begin
            do_something #{operator} return
          end while some_condition
        RUBY
      end

      it "registers an offense for \"#{operator}\" in post-until condition" do
        expect_offense(<<~RUBY, operator: operator)
          begin
            do_something
          end until a %{operator} b
                      ^{operator} Use `#{prefer}` instead of `#{operator}`.
        RUBY

        expect_correction(<<~RUBY)
          begin
            do_something
          end until a #{prefer} b
        RUBY
      end

      it "accepts \"#{operator}\" in post-until body" do
        expect_no_offenses(<<~RUBY)
          begin
            do_something #{operator} return
          end until some_condition
        RUBY
      end
    end

    %w[&& ||].each do |operator|
      it "accepts #{operator} inside of conditional" do
        expect_no_offenses(<<~RUBY)
          test if a #{operator} b
        RUBY
      end

      it "accepts #{operator} outside of conditional" do
        expect_no_offenses(<<~RUBY)
          x = a #{operator} b
        RUBY
      end
    end

    it 'autocorrects "and" with an inclusive flip-flop on the left' do
      expect_offense(<<~RUBY)
        if foo..bar and baz
                    ^^^ Use `&&` instead of `and`.
          do_something
        end
      RUBY

      expect_correction(<<~RUBY)
        if (foo..bar) && baz
          do_something
        end
      RUBY
    end

    it 'autocorrects "and" with an exclusive flip-flop on the right' do
      expect_offense(<<~RUBY)
        if foo and bar...baz
               ^^^ Use `&&` instead of `and`.
          do_something
        end
      RUBY

      expect_correction(<<~RUBY)
        if foo && (bar...baz)
          do_something
        end
      RUBY
    end
  end

  context 'when style is always' do
    cop_config = { 'EnforcedStyle' => 'always' }

    let(:cop_config) { cop_config }

    { 'and' => '&&', 'or' => '||' }.each do |operator, prefer|
      it "registers an offense for \"#{operator}\"" do
        expect_offense(<<~RUBY, operator: operator)
          test if a %{operator} b
                    ^{operator} Use `#{prefer}` instead of `#{operator}`.
        RUBY

        expect_correction(<<~RUBY)
          test if a #{prefer} b
        RUBY
      end

      it "autocorrects \"#{operator}\" inside def" do
        expect_offense(<<~RUBY, operator: operator)
          def z(a, b)
            return true if a %{operator} b
                             ^{operator} Use `#{prefer}` instead of `#{operator}`.
          end
        RUBY

        expect_correction(<<~RUBY)
          def z(a, b)
            return true if a #{prefer} b
          end
        RUBY
      end
    end

    it 'autocorrects "or" with an assignment on the left' do
      expect_offense(<<~RUBY)
        x = y or teststring.include? 'b'
              ^^ Use `||` instead of `or`.
      RUBY

      expect_correction(<<~RUBY)
        (x = y) || teststring.include?('b')
      RUBY
    end

    it 'autocorrects "or" with an assignment on the right' do
      expect_offense(<<~RUBY)
        teststring.include? 'b' or x = y
                                ^^ Use `||` instead of `or`.
      RUBY

      expect_correction(<<~RUBY)
        teststring.include?('b') || (x = y)
      RUBY
    end

    it 'autocorrects "or" with a one-line `in` pattern matching on the left', :ruby30 do
      expect_offense(<<~RUBY)
        arg in Symbol or raise TypeError, 'x'
                      ^^ Use `||` instead of `or`.
      RUBY

      expect_correction(<<~RUBY)
        (arg in Symbol) || raise(TypeError, 'x')
      RUBY
    end

    it 'autocorrects "or" with a one-line `in` pattern matching on the right', :ruby30 do
      expect_offense(<<~RUBY)
        foo or arg in Symbol
            ^^ Use `||` instead of `or`.
      RUBY

      expect_correction(<<~RUBY)
        foo || (arg in Symbol)
      RUBY
    end

    it 'autocorrects "and" with a one-line `=>` pattern matching on the right', :ruby30 do
      expect_offense(<<~RUBY)
        foo and arg => Symbol
            ^^^ Use `&&` instead of `and`.
      RUBY

      expect_correction(<<~RUBY)
        foo && (arg => Symbol)
      RUBY
    end

    it 'autocorrects "and" with a ternary on the right' do
      expect_offense(<<~RUBY)
        foo and bar ? baz : qux
            ^^^ Use `&&` instead of `and`.
      RUBY

      expect_correction(<<~RUBY)
        foo && (bar ? baz : qux)
      RUBY
    end

    it 'autocorrects "and" with a ternary on the left' do
      expect_offense(<<~RUBY)
        bar ? baz : qux and foo
                        ^^^ Use `&&` instead of `and`.
      RUBY

      expect_correction(<<~RUBY)
        (bar ? baz : qux) && foo
      RUBY
    end

    it 'autocorrects "and" with a keyword `if` without adding parentheses' do
      expect_offense(<<~RUBY)
        foo and if bar
            ^^^ Use `&&` instead of `and`.
          baz
        end
      RUBY

      expect_correction(<<~RUBY)
        foo && if bar
          baz
        end
      RUBY
    end

    it 'autocorrects "and" with an inclusive range on the right' do
      expect_offense(<<~RUBY)
        foo and bar..baz
            ^^^ Use `&&` instead of `and`.
      RUBY

      expect_correction(<<~RUBY)
        foo && (bar..baz)
      RUBY
    end

    it 'autocorrects "or" with an exclusive range on the left' do
      expect_offense(<<~RUBY)
        bar...baz or foo
                  ^^ Use `||` instead of `or`.
      RUBY

      expect_correction(<<~RUBY)
        (bar...baz) || foo
      RUBY
    end

    it 'autocorrects "and" with `defined?` without parentheses on the left' do
      expect_offense(<<~RUBY)
        defined? bar and foo
                     ^^^ Use `&&` instead of `and`.
      RUBY

      expect_correction(<<~RUBY)
        (defined? bar) && foo
      RUBY
    end

    it 'autocorrects "and" with `defined?` without parentheses on the right' do
      expect_offense(<<~RUBY)
        foo and defined? bar
            ^^^ Use `&&` instead of `and`.
      RUBY

      expect_correction(<<~RUBY)
        foo && (defined? bar)
      RUBY
    end

    it 'autocorrects "and" with `defined?` with parentheses without adding parentheses' do
      expect_offense(<<~RUBY)
        defined?(bar) and foo
                      ^^^ Use `&&` instead of `and`.
      RUBY

      expect_correction(<<~RUBY)
        defined?(bar) && foo
      RUBY
    end

    it 'autocorrects "and" with an Enumerable accessor on either side' do
      expect_offense(<<~RUBY)
        foo[:bar] and foo[:baz]
                  ^^^ Use `&&` instead of `and`.
      RUBY

      expect_correction(<<~RUBY)
        foo[:bar] && foo[:baz]
      RUBY
    end

    it 'autocorrects "and" with a binary operator method on either side without adding parentheses' do
      expect_offense(<<~RUBY)
        bar + baz and qux.quux ** corge
                  ^^^ Use `&&` instead of `and`.
      RUBY

      expect_correction(<<~RUBY)
        bar + baz && qux.quux ** corge
      RUBY
    end

    it 'autocorrects "or" with `%` and `<<` operator methods without adding parentheses' do
      expect_offense(<<~RUBY)
        bar % baz or qux << quux
                  ^^ Use `||` instead of `or`.
      RUBY

      expect_correction(<<~RUBY)
        bar % baz || qux << quux
      RUBY
    end

    it 'autocorrects "and" with an operator method called with a dot and adds parentheses' do
      expect_offense(<<~RUBY)
        foo and bar.+ baz
            ^^^ Use `&&` instead of `and`.
      RUBY

      expect_correction(<<~RUBY)
        foo && (bar.+ baz)
      RUBY
    end

    it 'autocorrects "and" with an operator method called with a dot and parenthesized arguments' do
      expect_offense(<<~RUBY)
        foo and bar.+(baz)
            ^^^ Use `&&` instead of `and`.
      RUBY

      expect_correction(<<~RUBY)
        foo && bar.+(baz)
      RUBY
    end

    it 'autocorrects "and" with an operator method called with a dot and a `do` block' do
      expect_offense(<<~RUBY)
        foo and bar.<< baz do
            ^^^ Use `&&` instead of `and`.
          x
        end
      RUBY

      expect_correction(<<~RUBY)
        foo && (bar.<< baz do
          x
        end)
      RUBY
    end

    it 'autocorrects "and" with a method chained onto an operator method called with a dot and a `do` block' do
      expect_offense(<<~RUBY)
        foo and bar.+ baz do |x|
            ^^^ Use `&&` instead of `and`.
          x
        end.qux
      RUBY

      expect_correction(<<~RUBY)
        foo && (bar.+ baz do |x|
          x
        end).qux
      RUBY
    end

    it 'autocorrects "and" with `[]` called with a dot' do
      expect_offense(<<~RUBY)
        foo and bar.[] baz
            ^^^ Use `&&` instead of `and`.
      RUBY

      expect_correction(<<~RUBY)
        foo && bar.[](baz)
      RUBY
    end

    it 'autocorrects "and" with an operator method called with a safe navigation operator' do
      expect_offense(<<~RUBY)
        foo and bar&.+ baz
            ^^^ Use `&&` instead of `and`.
      RUBY

      expect_correction(<<~RUBY)
        foo && bar&.+(baz)
      RUBY
    end

    { 'and' => '&&', 'or' => '||' }.each do |operator, prefer|
      it "warns on short-circuit (#{operator})" do
        expect_offense(<<~RUBY, operator: operator)
          x = a + b %{operator} return x
                    ^{operator} Use `#{prefer}` instead of `#{operator}`.
        RUBY

        expect_correction(<<~RUBY)
          (x = a + b) #{prefer} (return x)
        RUBY
      end

      it "also warns on non short-circuit (#{operator})" do
        expect_offense(<<~RUBY, operator: operator)
          x = a + b if a %{operator} b
                         ^{operator} Use `#{prefer}` instead of `#{operator}`.
        RUBY

        expect_correction(<<~RUBY)
          x = a + b if a #{prefer} b
        RUBY
      end

      it "also warns on non short-circuit (#{operator}) (unless)" do
        expect_offense(<<~RUBY, operator: operator)
          x = a + b unless a %{operator} b
                             ^{operator} Use `#{prefer}` instead of `#{operator}`.
        RUBY

        expect_correction(<<~RUBY)
          x = a + b unless a #{prefer} b
        RUBY
      end

      it "also warns on while (#{operator})" do
        expect_offense(<<~RUBY, operator: operator)
          x = a + b while a %{operator} b
                            ^{operator} Use `#{prefer}` instead of `#{operator}`.
        RUBY

        expect_correction(<<~RUBY)
          x = a + b while a #{prefer} b
        RUBY
      end

      it "also warns on until (#{operator})" do
        expect_offense(<<~RUBY, operator: operator)
          x = a + b until a %{operator} b
                            ^{operator} Use `#{prefer}` instead of `#{operator}`.
        RUBY

        expect_correction(<<~RUBY)
          x = a + b until a #{prefer} b
        RUBY
      end

      it "autocorrects \"#{operator}\" with #{prefer} in method calls" do
        expect_offense(<<~RUBY, operator: operator)
          method a %{operator} b
                   ^{operator} Use `#{prefer}` instead of `#{operator}`.
        RUBY

        expect_correction(<<~RUBY)
          method(a) #{prefer} b
        RUBY
      end

      it "autocorrects \"#{operator}\" with #{prefer} in method calls (2)" do
        expect_offense(<<~RUBY, operator: operator)
          method a,b %{operator} b
                     ^{operator} Use `#{prefer}` instead of `#{operator}`.
        RUBY

        expect_correction(<<~RUBY)
          method(a,b) #{prefer} b
        RUBY
      end

      it "autocorrects \"#{operator}\" with #{prefer} in method calls (3)" do
        expect_offense(<<~RUBY, operator: operator)
          obj.method a %{operator} b
                       ^{operator} Use `#{prefer}` instead of `#{operator}`.
        RUBY

        expect_correction(<<~RUBY)
          obj.method(a) #{prefer} b
        RUBY
      end

      it "autocorrects \"#{operator}\" with #{prefer} in method calls (4)" do
        expect_offense(<<~RUBY, operator: operator)
          obj.method a,b %{operator} b
                         ^{operator} Use `#{prefer}` instead of `#{operator}`.
        RUBY

        expect_correction(<<~RUBY)
          obj.method(a,b) #{prefer} b
        RUBY
      end

      it "autocorrects \"#{operator}\" with #{prefer} and doesn't add extra parentheses" do
        expect_offense(<<~RUBY, operator: operator)
          method(a, b) %{operator} b
                       ^{operator} Use `#{prefer}` instead of `#{operator}`.
        RUBY

        expect_correction(<<~RUBY)
          method(a, b) #{prefer} b
        RUBY
      end

      it "autocorrects \"#{operator}\" with #{prefer} and adds parentheses to expr" do
        expect_offense(<<~RUBY, operator: operator)
          b %{operator} method a,b
            ^{operator} Use `#{prefer}` instead of `#{operator}`.
        RUBY

        expect_correction(<<~RUBY)
          b #{prefer} method(a,b)
        RUBY
      end
    end

    context 'with `return` without arguments on the right' do
      it 'autocorrects "and" with && without adding parentheses' do
        expect_offense(<<~RUBY)
          foo and return
              ^^^ Use `&&` instead of `and`.
        RUBY

        expect_correction(<<~RUBY)
          foo && return
        RUBY
      end
    end

    context 'with `return` with arguments on the right' do
      it 'autocorrects "and" with && and adds parentheses' do
        expect_offense(<<~RUBY)
          foo and return x
              ^^^ Use `&&` instead of `and`.
        RUBY

        expect_correction(<<~RUBY)
          foo && (return x)
        RUBY
      end
    end

    context 'with a method call with arguments and a `do` block on the right' do
      it 'autocorrects "and" with && and adds parentheses to the arguments' do
        expect_offense(<<~RUBY)
          foo and bar baz do |x|
              ^^^ Use `&&` instead of `and`.
            x
          end
        RUBY

        expect_correction(<<~RUBY)
          foo && bar(baz) do |x|
            x
          end
        RUBY
      end

      it 'autocorrects "and" with && and adds parentheses to the arguments with a numblock' do
        expect_offense(<<~RUBY)
          foo and bar baz do
              ^^^ Use `&&` instead of `and`.
            _1
          end
        RUBY

        expect_correction(<<~RUBY)
          foo && bar(baz) do
            _1
          end
        RUBY
      end

      it 'autocorrects "and" with && and adds parentheses to the arguments with an itblock', :ruby34 do
        expect_offense(<<~RUBY)
          foo and bar baz do
              ^^^ Use `&&` instead of `and`.
            it
          end
        RUBY

        expect_correction(<<~RUBY)
          foo && bar(baz) do
            it
          end
        RUBY
      end

      it 'autocorrects "and" with && and adds parentheses to the arguments when a method is chained onto the block' do
        expect_offense(<<~RUBY)
          foo and bar baz do |x|
              ^^^ Use `&&` instead of `and`.
            x
          end.qux
        RUBY

        expect_correction(<<~RUBY)
          foo && bar(baz) do |x|
            x
          end.qux
        RUBY
      end

      it 'autocorrects "and" with && and adds parentheses to both calls when a method with arguments is chained onto the block' do
        expect_offense(<<~RUBY)
          foo and bar baz do |x|
              ^^^ Use `&&` instead of `and`.
            x
          end.qux quux
        RUBY

        expect_correction(<<~RUBY)
          foo && bar(baz) do |x|
            x
          end.qux(quux)
        RUBY
      end
    end

    context 'with !obj.method arg and a `do` block on the right' do
      it 'autocorrects "and" with && and adds parentheses to the arguments' do
        expect_offense(<<~RUBY)
          foo and !bar.baz qux do |x|
              ^^^ Use `&&` instead of `and`.
            x
          end
        RUBY

        expect_correction(<<~RUBY)
          foo && !bar.baz(qux) do |x|
            x
          end
        RUBY
      end

      it 'autocorrects "and" with && and adds parentheses to the arguments of a receiverless call' do
        expect_offense(<<~RUBY)
          foo and !bar baz do |x|
              ^^^ Use `&&` instead of `and`.
            x
          end
        RUBY

        expect_correction(<<~RUBY)
          foo && !bar(baz) do |x|
            x
          end
        RUBY
      end
    end

    context 'with `next`/`break` with arguments on the right' do
      it 'autocorrects and adds parentheses' do
        expect_offense(<<~RUBY)
          items.each do |item|
            foo and next 1
                ^^^ Use `&&` instead of `and`.
            bar and break 2
                ^^^ Use `&&` instead of `and`.
          end
        RUBY

        expect_correction(<<~RUBY)
          items.each do |item|
            foo && (next 1)
            bar && (break 2)
          end
        RUBY
      end
    end

    context 'with `yield` with arguments on the right' do
      it 'autocorrects and adds parentheses' do
        expect_offense(<<~RUBY)
          def m
            foo and yield 1
                ^^^ Use `&&` instead of `and`.
          end
        RUBY

        expect_correction(<<~RUBY)
          def m
            foo && (yield 1)
          end
        RUBY
      end
    end

    context 'with `super` with arguments' do
      it 'autocorrects "and" with && and adds parentheses to the arguments on the right' do
        expect_offense(<<~RUBY)
          def m
            foo and super baz
                ^^^ Use `&&` instead of `and`.
          end
        RUBY

        expect_correction(<<~RUBY)
          def m
            foo && super(baz)
          end
        RUBY
      end

      it 'autocorrects "and" with && and adds parentheses to the arguments on the left' do
        expect_offense(<<~RUBY)
          def m
            super baz and foo
                      ^^^ Use `&&` instead of `and`.
          end
        RUBY

        expect_correction(<<~RUBY)
          def m
            super(baz) && foo
          end
        RUBY
      end

      it 'autocorrects "and" with && and adds parentheses to the arguments when it takes a `do` block' do
        expect_offense(<<~RUBY)
          def m
            foo and super baz do |x|
                ^^^ Use `&&` instead of `and`.
              x
            end
          end
        RUBY

        expect_correction(<<~RUBY)
          def m
            foo && super(baz) do |x|
              x
            end
          end
        RUBY
      end

      it 'autocorrects "and" with && and adds parentheses to the arguments when negated' do
        expect_offense(<<~RUBY)
          def m
            foo and !super baz
                ^^^ Use `&&` instead of `and`.
          end
        RUBY

        expect_correction(<<~RUBY)
          def m
            foo && !super(baz)
          end
        RUBY
      end
    end

    context 'with `super` without arguments' do
      it 'autocorrects "and" with && without adding parentheses' do
        expect_offense(<<~RUBY)
          def m
            foo and super
                ^^^ Use `&&` instead of `and`.
          end
        RUBY

        expect_correction(<<~RUBY)
          def m
            foo && super
          end
        RUBY
      end
    end

    context 'with !obj.method arg on right' do
      it 'autocorrects "and" with && and adds parens' do
        expect_offense(<<~RUBY)
          x and !obj.method arg
            ^^^ Use `&&` instead of `and`.
        RUBY

        expect_correction(<<~RUBY)
          x && !obj.method(arg)
        RUBY
      end
    end

    context 'with obj&.method arg on right' do
      it 'autocorrects "and" with && and adds parens' do
        expect_offense(<<~RUBY)
          x and obj&.method arg
            ^^^ Use `&&` instead of `and`.
        RUBY

        expect_correction(<<~RUBY)
          x && obj&.method(arg)
        RUBY
      end
    end

    context 'with !obj&.method arg on right' do
      it 'autocorrects "and" with && and adds parens' do
        expect_offense(<<~RUBY)
          x and !obj&.method arg
            ^^^ Use `&&` instead of `and`.
        RUBY

        expect_correction(<<~RUBY)
          x && !obj&.method(arg)
        RUBY
      end
    end

    context 'with !obj.method arg on left' do
      it 'autocorrects "and" with && and adds parens' do
        expect_offense(<<~RUBY)
          !obj.method arg and x
                          ^^^ Use `&&` instead of `and`.
        RUBY

        expect_correction(<<~RUBY)
          !obj.method(arg) && x
        RUBY
      end
    end

    context 'with obj.method = arg on left' do
      it 'autocorrects "and" with && and adds parens' do
        expect_offense(<<~RUBY)
          obj.method = arg and x
                           ^^^ Use `&&` instead of `and`.
        RUBY

        expect_correction(<<~RUBY)
          (obj.method = arg) && x
        RUBY
      end
    end

    context 'with obj.method= arg on left' do
      it 'autocorrects "and" with && and adds parens' do
        expect_offense(<<~RUBY)
          obj.method= arg and x
                          ^^^ Use `&&` instead of `and`.
        RUBY

        expect_correction(<<~RUBY)
          (obj.method= arg) && x
        RUBY
      end
    end

    context 'with predicate method with arg without space on right' do
      it 'autocorrects "or" with || and adds parens' do
        expect_offense(<<~RUBY)
          false or 3.is_a?Integer
                ^^ Use `||` instead of `or`.
        RUBY

        expect_correction(<<~RUBY)
          false || 3.is_a?(Integer)
        RUBY
      end

      it 'autocorrects "and" with && and adds parens' do
        expect_offense(<<~RUBY)
          false and 3.is_a?Integer
                ^^^ Use `&&` instead of `and`.
        RUBY

        expect_correction(<<~RUBY)
          false && 3.is_a?(Integer)
        RUBY
      end
    end

    context 'with two predicate methods with args without spaces on right' do
      it 'autocorrects "or" with || and adds parens' do
        expect_offense(<<~RUBY)
          '1'.is_a?Integer or 1.is_a?Integer
                           ^^ Use `||` instead of `or`.
        RUBY

        expect_correction(<<~RUBY)
          '1'.is_a?(Integer) || 1.is_a?(Integer)
        RUBY
      end

      it 'autocorrects "and" with && and adds parens' do
        expect_offense(<<~RUBY)
          '1'.is_a?Integer and 1.is_a?Integer
                           ^^^ Use `&&` instead of `and`.
        RUBY

        expect_correction(<<~RUBY)
          '1'.is_a?(Integer) && 1.is_a?(Integer)
        RUBY
      end
    end

    context 'with one predicate method without space on right and another method' do
      it 'autocorrects "or" with || and adds parens' do
        expect_offense(<<~RUBY)
          '1'.is_a?Integer or 1.is_a? Integer
                           ^^ Use `||` instead of `or`.
        RUBY

        expect_correction(<<~RUBY)
          '1'.is_a?(Integer) || 1.is_a?(Integer)
        RUBY
      end

      it 'autocorrects "and" with && and adds parens' do
        expect_offense(<<~RUBY)
          '1'.is_a?Integer and 1.is_a? Integer
                           ^^^ Use `&&` instead of `and`.
        RUBY

        expect_correction(<<~RUBY)
          '1'.is_a?(Integer) && 1.is_a?(Integer)
        RUBY
      end
    end

    context 'with `not` expression on right' do
      it 'autocorrects "and" with && and adds parens' do
        expect_offense(<<~RUBY)
          x and not arg
            ^^^ Use `&&` instead of `and`.
        RUBY

        expect_correction(<<~RUBY)
          x && (not arg)
        RUBY
      end
    end

    context 'with `not` expression on left' do
      it 'autocorrects "and" with && and adds parens' do
        expect_offense(<<~RUBY)
          not arg and x
                  ^^^ Use `&&` instead of `and`.
        RUBY

        expect_correction(<<~RUBY)
          (not arg) && x
        RUBY
      end
    end

    context 'with !variable on left' do
      it "doesn't crash and burn" do
        # regression test; see GH issue 2482
        expect_offense(<<~RUBY)
          !var or var.empty?
               ^^ Use `||` instead of `or`.
        RUBY

        expect_correction(<<~RUBY)
          !var || var.empty?
        RUBY
      end
    end

    context 'within a nested begin node' do
      # regression test; see GH issue 2531
      it 'autocorrects "and" with && and adds parens' do
        expect_offense(<<~RUBY)
          def x
          end

          def y
            a = b and a.c
                  ^^^ Use `&&` instead of `and`.
          end
        RUBY

        expect_correction(<<~RUBY)
          def x
          end

          def y
            (a = b) && a.c
          end
        RUBY
      end
    end

    context 'when left hand side is a comparison method' do
      # Regression: https://github.com/rubocop/rubocop/issues/4451
      it 'autocorrects "and" with && and adds parens' do
        expect_offense(<<~RUBY)
          foo == bar and baz
                     ^^^ Use `&&` instead of `and`.
        RUBY

        expect_correction(<<~RUBY)
          (foo == bar) && baz
        RUBY
      end
    end

    context 'when `or` precedes `and`' do
      it 'registers an offense and corrects' do
        expect_offense(<<~RUBY)
          foo or bar and baz
              ^^ Use `||` instead of `or`.
                     ^^^ Use `&&` instead of `and`.
        RUBY

        expect_correction(<<~RUBY)
          (foo || bar) && baz
        RUBY
      end
    end

    context 'when `or` precedes `&&`' do
      it 'registers an offense and corrects' do
        expect_offense(<<~RUBY)
          foo or bar && baz
              ^^ Use `||` instead of `or`.
        RUBY

        expect_correction(<<~RUBY)
          foo || bar && baz
        RUBY
      end
    end

    context 'when `and` precedes `or`' do
      it 'registers an offense and corrects' do
        expect_offense(<<~RUBY)
          foo and bar or baz
              ^^^ Use `&&` instead of `and`.
                      ^^ Use `||` instead of `or`.
        RUBY

        expect_correction(<<~RUBY)
          foo && bar || baz
        RUBY
      end
    end

    context 'when `and` precedes `||`' do
      it 'registers an offense and corrects' do
        expect_offense(<<~RUBY)
          foo and bar || baz
              ^^^ Use `&&` instead of `and`.
        RUBY

        expect_correction(<<~RUBY)
          foo && (bar || baz)
        RUBY
      end
    end

    context 'within a nested begin node with one child only' do
      # regression test; see GH issue 2531
      it 'autocorrects "and" with && and adds parens' do
        expect_offense(<<~RUBY)
          (def y
            a = b and a.c
                  ^^^ Use `&&` instead of `and`.
          end)
        RUBY

        expect_correction(<<~RUBY)
          (def y
            (a = b) && a.c
          end)
        RUBY
      end
    end

    context 'with a file which contains __FILE__' do
      # regression test; see GH issue 2609
      it 'autocorrects "or" with ||' do
        expect_offense(<<~RUBY)
          APP_ROOT = Pathname.new File.expand_path('../../', __FILE__)
          system('bundle check') or system!('bundle install')
                                 ^^ Use `||` instead of `or`.
        RUBY

        expect_correction(<<~RUBY)
          APP_ROOT = Pathname.new File.expand_path('../../', __FILE__)
          system('bundle check') || system!('bundle install')
        RUBY
      end
    end
  end
end
