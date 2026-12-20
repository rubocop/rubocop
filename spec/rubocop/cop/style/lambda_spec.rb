# frozen_string_literal: true

RSpec.describe RuboCop::Cop::Style::Lambda, :config do
  describe '.autocorrect_incompatible_with' do
    it 'declares `Style::SymbolProc` as incompatible to avoid producing `->(x)(&:method)`' do
      expect(described_class.autocorrect_incompatible_with).to include(RuboCop::Cop::Style::SymbolProc)
    end
  end

  context 'with enforced `lambda` style' do
    let(:cop_config) { { 'EnforcedStyle' => 'lambda' } }

    context 'with a single line lambda literal' do
      context 'with arguments' do
        it 'registers an offense' do
          expect_offense(<<~RUBY)
            f = ->(x) { x }
                ^^ Use the `lambda` method for all lambdas.
          RUBY

          expect_correction(<<~RUBY)
            f = lambda { |x| x }
          RUBY
        end
      end

      context 'with a default value that needs parentheses between pipes' do
        it 'registers an offense and corrects a range default' do
          expect_offense(<<~RUBY)
            f = ->(x = ..y) { x }
                ^^ Use the `lambda` method for all lambdas.
          RUBY

          expect_correction(<<~RUBY)
            f = lambda { |x = (..y)| x }
          RUBY
        end

        it 'registers an offense and corrects an endless range default' do
          expect_offense(<<~RUBY)
            f = ->(x = y..) { x }
                ^^ Use the `lambda` method for all lambdas.
          RUBY

          expect_correction(<<~RUBY)
            f = lambda { |x = (y..)| x }
          RUBY
        end

        it 'registers an offense and corrects an exclusive range default' do
          expect_offense(<<~RUBY)
            f = ->(x = y...z) { x }
                ^^ Use the `lambda` method for all lambdas.
          RUBY

          expect_correction(<<~RUBY)
            f = lambda { |x = (y...z)| x }
          RUBY
        end

        it 'registers an offense and corrects a binary operator default' do
          expect_offense(<<~RUBY)
            f = ->(x = y + z) { x }
                ^^ Use the `lambda` method for all lambdas.
          RUBY

          expect_correction(<<~RUBY)
            f = lambda { |x = (y + z)| x }
          RUBY
        end

        it 'registers an offense and corrects a unary operator default' do
          expect_offense(<<~RUBY)
            f = ->(x = -y) { x }
                ^^ Use the `lambda` method for all lambdas.
          RUBY

          expect_correction(<<~RUBY)
            f = lambda { |x = (-y)| x }
          RUBY
        end

        it 'registers an offense and corrects a negated default' do
          expect_offense(<<~RUBY)
            f = ->(x = !y) { x }
                ^^ Use the `lambda` method for all lambdas.
          RUBY

          expect_correction(<<~RUBY)
            f = lambda { |x = (!y)| x }
          RUBY
        end

        it 'registers an offense and corrects a ternary default' do
          expect_offense(<<~RUBY)
            f = ->(x = y ? z : w) { x }
                ^^ Use the `lambda` method for all lambdas.
          RUBY

          expect_correction(<<~RUBY)
            f = lambda { |x = (y ? z : w)| x }
          RUBY
        end

        it 'registers an offense and corrects an `&&` default' do
          expect_offense(<<~RUBY)
            f = ->(x = y && z) { x }
                ^^ Use the `lambda` method for all lambdas.
          RUBY

          expect_correction(<<~RUBY)
            f = lambda { |x = (y && z)| x }
          RUBY
        end

        it 'registers an offense and corrects an `||` default' do
          expect_offense(<<~RUBY)
            f = ->(x = y || z) { x }
                ^^ Use the `lambda` method for all lambdas.
          RUBY

          expect_correction(<<~RUBY)
            f = lambda { |x = (y || z)| x }
          RUBY
        end

        it 'registers an offense and corrects a keyword argument default' do
          expect_offense(<<~RUBY)
            f = ->(x: ..y) { x }
                ^^ Use the `lambda` method for all lambdas.
          RUBY

          expect_correction(<<~RUBY)
            f = lambda { |x: (..y)| x }
          RUBY
        end
      end

      context 'with a default value that does not need parentheses' do
        it 'registers an offense and corrects an index default' do
          expect_offense(<<~RUBY)
            f = ->(x = y[1]) { x }
                ^^ Use the `lambda` method for all lambdas.
          RUBY

          expect_correction(<<~RUBY)
            f = lambda { |x = y[1]| x }
          RUBY
        end

        it 'registers an offense and corrects an already parenthesized default' do
          expect_offense(<<~RUBY)
            f = ->(x = (..y)) { x }
                ^^ Use the `lambda` method for all lambdas.
          RUBY

          expect_correction(<<~RUBY)
            f = lambda { |x = (..y)| x }
          RUBY
        end

        it 'registers an offense and corrects a literal default' do
          expect_offense(<<~RUBY)
            f = ->(x = 1) { x }
                ^^ Use the `lambda` method for all lambdas.
          RUBY

          expect_correction(<<~RUBY)
            f = lambda { |x = 1| x }
          RUBY
        end
      end

      context 'with block-local (shadow) arguments' do
        it 'preserves the shadow argument separator' do
          expect_offense(<<~RUBY)
            f = ->(x; y) { x }
                ^^ Use the `lambda` method for all lambdas.
          RUBY

          expect_correction(<<~RUBY)
            f = lambda { |x; y| x }
          RUBY
        end
      end

      context 'without arguments' do
        it 'registers an offense' do
          expect_offense(<<~RUBY)
            f = -> { x }
                ^^ Use the `lambda` method for all lambdas.
          RUBY

          expect_correction(<<~RUBY)
            f = lambda { x }
          RUBY
        end
      end

      context 'with a lambda literal in a default value' do
        it 'registers an offense and corrects both lambdas' do
          expect_offense(<<~RUBY)
            f = ->(x = ->(y) { y }) { x }
                       ^^ Use the `lambda` method for all lambdas.
                ^^ Use the `lambda` method for all lambdas.
          RUBY

          expect_correction(<<~RUBY)
            f = lambda { |x = lambda { |y| y }| x }
          RUBY
        end
      end

      context 'without argument parens and spaces' do
        it 'registers an offense' do
          expect_offense(<<~RUBY)
            f = ->x{ p x }
                ^^ Use the `lambda` method for all lambdas.
          RUBY

          expect_correction(<<~RUBY)
            f = lambda{ |x| p x }
          RUBY
        end
      end
    end

    context 'with a multiline lambda literal' do
      context 'with arguments' do
        it 'registers an offense' do
          expect_offense(<<~RUBY)
            f = ->(x) do
                ^^ Use the `lambda` method for all lambdas.
              x
            end
          RUBY

          expect_correction(<<~RUBY)
            f = lambda do |x|
              x
            end
          RUBY
        end
      end

      context 'without arguments' do
        it 'registers an offense' do
          expect_offense(<<~RUBY)
            f = -> do
                ^^ Use the `lambda` method for all lambdas.
              x
            end
          RUBY

          expect_correction(<<~RUBY)
            f = lambda do
              x
            end
          RUBY
        end
      end
    end

    context 'with a multiline lambda literal inside an argument' do
      it 'uses braces when the lambda is an argument of `super`' do
        expect_offense(<<~RUBY)
          super ->(x) do
                ^^ Use the `lambda` method for all lambdas.
            x
          end
        RUBY

        expect_correction(<<~RUBY)
          super lambda { |x|
            x
          }
        RUBY
      end

      it 'uses braces when the lambda is the receiver of an unparenthesized argument' do
        expect_offense(<<~RUBY)
          foo ->(x) do
              ^^ Use the `lambda` method for all lambdas.
            x
          end.curry
        RUBY

        expect_correction(<<~RUBY)
          foo lambda { |x|
            x
          }.curry
        RUBY
      end

      it 'uses braces when the lambda is an operand in an unparenthesized argument' do
        expect_offense(<<~RUBY)
          foo a || ->(x) do
                   ^^ Use the `lambda` method for all lambdas.
            x
          end
        RUBY

        expect_correction(<<~RUBY)
          foo a || lambda { |x|
            x
          }
        RUBY
      end

      it 'keeps `do`...`end` when the lambda is inside parentheses' do
        expect_offense(<<~RUBY)
          foo(->(x) do
              ^^ Use the `lambda` method for all lambdas.
            x
          end.curry)
        RUBY

        expect_correction(<<~RUBY)
          foo(lambda do |x|
            x
          end.curry)
        RUBY
      end

      it 'keeps `do`...`end` when the lambda is inside an array literal' do
        expect_offense(<<~RUBY)
          foo [->(x) do
               ^^ Use the `lambda` method for all lambdas.
            x
          end]
        RUBY

        expect_correction(<<~RUBY)
          foo [lambda do |x|
            x
          end]
        RUBY
      end
    end

    context 'with a lambda literal in a pattern', :ruby27 do
      it 'does not register an offense for a lambda literal as an `in` pattern' do
        expect_no_offenses(<<~RUBY)
          case value
          in -> { _1.positive? }
          end
        RUBY
      end

      it 'does not register an offense for a lambda literal nested in an array pattern' do
        expect_no_offenses(<<~RUBY)
          case value
          in [String, Hash | -> { _1.positive? }]
          end
        RUBY
      end

      it 'does not register an offense for a lambda literal in a one-line pattern match' do
        expect_no_offenses(<<~RUBY)
          value in -> { _1.positive? }
        RUBY
      end

      it 'registers an offense for a lambda literal in a pinned expression', :ruby31 do
        expect_offense(<<~RUBY)
          case value
          in ^(-> { _1.positive? }) => x
               ^^ Use the `lambda` method for all lambdas.
          end
        RUBY

        expect_correction(<<~RUBY)
          case value
          in ^(lambda { _1.positive? }) => x
          end
        RUBY
      end

      it 'registers an offense for a lambda literal in a guard clause' do
        expect_offense(<<~RUBY)
          case value
          in x if -> { _1.positive? }.call(x)
                  ^^ Use the `lambda` method for all lambdas.
          end
        RUBY

        expect_correction(<<~RUBY)
          case value
          in x if lambda { _1.positive? }.call(x)
          end
        RUBY
      end
    end
  end

  context 'with enforced `literal` style' do
    let(:cop_config) { { 'EnforcedStyle' => 'literal' } }

    context 'with a single line lambda method call' do
      context 'with arguments' do
        it 'registers an offense' do
          expect_offense(<<~RUBY)
            f = lambda { |x| x }
                ^^^^^^ Use the `-> { ... }` lambda literal syntax for all lambdas.
          RUBY

          expect_correction(<<~RUBY)
            f = ->(x) { x }
          RUBY
        end
      end

      context 'without arguments' do
        it 'registers an offense' do
          expect_offense(<<~RUBY)
            f = lambda { x }
                ^^^^^^ Use the `-> { ... }` lambda literal syntax for all lambdas.
          RUBY

          expect_correction(<<~RUBY)
            f = -> { x }
          RUBY
        end
      end

      context 'with block-local (shadow) arguments' do
        it 'preserves the shadow argument separator' do
          expect_offense(<<~RUBY)
            f = lambda { |x; y| x }
                ^^^^^^ Use the `-> { ... }` lambda literal syntax for all lambdas.
          RUBY

          expect_correction(<<~RUBY)
            f = ->(x; y) { x }
          RUBY
        end
      end

      context 'with a lambda method call in a default value' do
        it 'registers an offense and corrects both lambdas' do
          expect_offense(<<~RUBY)
            f = lambda { |x = lambda { |y| y }| x }
                              ^^^^^^ Use the `-> { ... }` lambda literal syntax for all lambdas.
                ^^^^^^ Use the `-> { ... }` lambda literal syntax for all lambdas.
          RUBY

          expect_correction(<<~RUBY)
            f = ->(x = ->(y) { y }) { x }
          RUBY
        end
      end

      context 'when `Layout/SpaceInsideParens` is `EnforcedStyle: space`' do
        let(:other_cops) do
          { 'Layout/SpaceInsideParens' => { 'Enabled' => true, 'EnforcedStyle' => 'space' } }
        end

        it 'registers an offense and corrects with spaces inside the parentheses' do
          expect_offense(<<~RUBY)
            f = lambda { |x, y| x }
                ^^^^^^ Use the `-> { ... }` lambda literal syntax for all lambdas.
          RUBY

          expect_correction(<<~RUBY)
            f = ->( x, y ) { x }
          RUBY
        end
      end

      context 'when `Layout/SpaceInsideParens` is `EnforcedStyle: space` but disabled' do
        let(:other_cops) do
          { 'Layout/SpaceInsideParens' => { 'Enabled' => false, 'EnforcedStyle' => 'space' } }
        end

        it 'registers an offense and corrects without spaces inside the parentheses' do
          expect_offense(<<~RUBY)
            f = lambda { |x, y| x }
                ^^^^^^ Use the `-> { ... }` lambda literal syntax for all lambdas.
          RUBY

          expect_correction(<<~RUBY)
            f = ->(x, y) { x }
          RUBY
        end
      end

      context 'when `Layout/SpaceInLambdaLiteral` is `EnforcedStyle: require_space`' do
        let(:other_cops) do
          { 'Layout/SpaceInLambdaLiteral' => { 'Enabled' => true,
                                               'EnforcedStyle' => 'require_space' } }
        end

        it 'registers an offense and corrects with a space before the parentheses' do
          expect_offense(<<~RUBY)
            f = lambda { |x, y| x }
                ^^^^^^ Use the `-> { ... }` lambda literal syntax for all lambdas.
          RUBY

          expect_correction(<<~RUBY)
            f = -> (x, y) { x }
          RUBY
        end
      end

      context 'when `Layout/SpaceInLambdaLiteral` is `EnforcedStyle: require_space` but disabled' do
        let(:other_cops) do
          { 'Layout/SpaceInLambdaLiteral' => { 'Enabled' => false,
                                               'EnforcedStyle' => 'require_space' } }
        end

        it 'registers an offense and corrects without a space before the parentheses' do
          expect_offense(<<~RUBY)
            f = lambda { |x, y| x }
                ^^^^^^ Use the `-> { ... }` lambda literal syntax for all lambdas.
          RUBY

          expect_correction(<<~RUBY)
            f = ->(x, y) { x }
          RUBY
        end
      end
    end

    context 'with a multiline lambda method call' do
      context 'with arguments' do
        it 'registers an offense' do
          expect_offense(<<~RUBY)
            f = lambda do |x|
                ^^^^^^ Use the `-> { ... }` lambda literal syntax for all lambdas.
              x
            end
          RUBY

          expect_correction(<<~RUBY)
            f = ->(x) do
              x
            end
          RUBY
        end
      end

      context 'without arguments' do
        it 'registers an offense' do
          expect_offense(<<~RUBY)
            f = lambda do
                ^^^^^^ Use the `-> { ... }` lambda literal syntax for all lambdas.
              x
            end
          RUBY

          expect_correction(<<~RUBY)
            f = -> do
              x
            end
          RUBY
        end
      end
    end
  end

  context 'with default `line_count_dependent` style' do
    let(:cop_config) { { 'EnforcedStyle' => 'line_count_dependent' } }

    context 'with a single line lambda method call' do
      context 'with arguments' do
        it 'registers an offense' do
          expect_offense(<<~RUBY)
            f = lambda { |x| x }
                ^^^^^^ Use the `-> { ... }` lambda literal syntax for single line lambdas.
          RUBY

          expect_correction(<<~RUBY)
            f = ->(x) { x }
          RUBY
        end
      end

      context 'without arguments' do
        it 'registers an offense' do
          expect_offense(<<~RUBY)
            f = lambda { x }
                ^^^^^^ Use the `-> { ... }` lambda literal syntax for single line lambdas.
          RUBY

          expect_correction(<<~RUBY)
            f = -> { x }
          RUBY
        end
      end
    end

    context 'with a multiline lambda method call' do
      it 'does not register an offense' do
        expect_no_offenses(<<~RUBY)
          l = lambda do |x|
            x
          end
        RUBY
      end
    end

    context 'with a single line lambda literal' do
      it 'does not register an offense' do
        expect_no_offenses(<<~RUBY)
          lambda = ->(x) { x }
          lambda.(1)
        RUBY
      end
    end

    context '>= Ruby 2.7', :ruby27 do
      context 'when using numbered parameter' do
        context 'with a single line lambda method call' do
          it 'registers an offense' do
            expect_offense(<<~RUBY)
              f = lambda { _1 }
                  ^^^^^^ Use the `-> { ... }` lambda literal syntax for single line lambdas.
            RUBY

            expect_correction(<<~RUBY)
              f = -> { _1 }
            RUBY
          end
        end

        context 'with a multiline `->` call' do
          it 'registers an offense' do
            expect_offense(<<~RUBY)
              -> {
              ^^ Use the `lambda` method for multiline lambdas.
                _1.do_something
              }
            RUBY

            expect_correction(<<~RUBY)
              lambda {
                _1.do_something
              }
            RUBY
          end
        end

        context 'with a multiline lambda method call' do
          it 'does not register an offense' do
            expect_no_offenses(<<~RUBY)
              l = lambda do
                _1
              end
            RUBY
          end
        end

        context 'with a single line lambda literal' do
          it 'does not register an offense' do
            expect_no_offenses(<<~RUBY)
              lambda = -> { _1 }
              lambda.(1)
            RUBY
          end
        end
      end
    end

    context '>= Ruby 3.4', :ruby34 do
      context 'when using `it` parameter' do
        context 'with a single line lambda method call' do
          it 'registers an offense' do
            expect_offense(<<~RUBY)
              f = lambda { it }
                  ^^^^^^ Use the `-> { ... }` lambda literal syntax for single line lambdas.
            RUBY

            expect_correction(<<~RUBY)
              f = -> { it }
            RUBY
          end
        end

        context 'with a multiline `->` call' do
          it 'registers an offense' do
            expect_offense(<<~RUBY)
              -> {
              ^^ Use the `lambda` method for multiline lambdas.
                it.do_something
              }
            RUBY

            expect_correction(<<~RUBY)
              lambda {
                it.do_something
              }
            RUBY
          end
        end

        context 'with a multiline lambda method call' do
          it 'does not register an offense' do
            expect_no_offenses(<<~RUBY)
              l = lambda do
                it
              end
            RUBY
          end
        end

        context 'with a single line lambda literal' do
          it 'does not register an offense' do
            expect_no_offenses(<<~RUBY)
              lambda = -> { it }
              lambda.(1)
            RUBY
          end
        end
      end
    end

    context 'with a multiline lambda literal' do
      context 'with arguments' do
        it 'registers an offense' do
          expect_offense(<<~RUBY)
            f = ->(x) do
                ^^ Use the `lambda` method for multiline lambdas.
              x
            end
          RUBY

          expect_correction(<<~RUBY)
            f = lambda do |x|
              x
            end
          RUBY
        end
      end

      context 'without arguments' do
        it 'registers an offense' do
          expect_offense(<<~RUBY)
            f = -> do
                ^^ Use the `lambda` method for multiline lambdas.
              x
            end
          RUBY

          expect_correction(<<~RUBY)
            f = lambda do
              x
            end
          RUBY
        end
      end
    end

    context 'unusual lack of spacing' do
      # The lack of spacing shown here is valid ruby syntax,
      # and can be the result of previous autocorrects re-writing
      # a multi-line `->(x){ ... }` to `->(x)do ... end`.
      # See rubocop/cop/style/block_delimiters.rb.
      # Tests correction of an issue resulting in `lambdado` syntax errors.
      context 'without any spacing' do
        it 'registers an offense' do
          expect_offense(<<~RUBY)
            ->(x)do
            ^^ Use the `lambda` method for multiline lambdas.
              x
            end
          RUBY

          expect_correction(<<~RUBY)
            lambda do |x|
              x
            end
          RUBY
        end
      end

      context 'without spacing after arguments' do
        it 'registers an offense' do
          expect_offense(<<~RUBY)
            -> (x)do
            ^^ Use the `lambda` method for multiline lambdas.
              x
            end
          RUBY

          expect_correction(<<~RUBY)
            lambda do |x|
              x
            end
          RUBY
        end
      end

      context 'without spacing before arguments' do
        it 'registers an offense' do
          expect_offense(<<~RUBY)
            ->(x) do
            ^^ Use the `lambda` method for multiline lambdas.
              x
            end
          RUBY

          expect_correction(<<~RUBY)
            lambda do |x|
              x
            end
          RUBY
        end
      end

      context 'with a multiline lambda literal' do
        context 'with empty arguments' do
          it 'registers an offense' do
            expect_offense(<<~RUBY)
              ->()do
              ^^ Use the `lambda` method for multiline lambdas.
                x
              end
            RUBY

            expect_correction(<<~RUBY)
              lambda do
                x
              end
            RUBY
          end
        end

        context 'with no arguments and bad spacing' do
          it 'registers an offense' do
            expect_offense(<<~RUBY)
              -> ()do
              ^^ Use the `lambda` method for multiline lambdas.
                x
              end
            RUBY

            expect_correction(<<~RUBY)
              lambda do
                x
              end
            RUBY
          end
        end

        context 'with no arguments and no spacing' do
          it 'registers an offense' do
            expect_offense(<<~RUBY)
              ->do
              ^^ Use the `lambda` method for multiline lambdas.
                x
              end
            RUBY

            expect_correction(<<~RUBY)
              lambda do
                x
              end
            RUBY
          end
        end

        context 'without parentheses' do
          it 'registers an offense' do
            expect_offense(<<~RUBY)
              -> hello do
              ^^ Use the `lambda` method for multiline lambdas.
                puts hello
              end
            RUBY

            expect_correction(<<~RUBY)
              lambda do |hello|
                puts hello
              end
            RUBY
          end
        end

        context 'with no parentheses and bad spacing' do
          it 'registers an offense' do
            expect_offense(<<~RUBY)
              ->   hello  do
              ^^ Use the `lambda` method for multiline lambdas.
                puts hello
              end
            RUBY

            expect_correction(<<~RUBY)
              lambda do |hello|
                puts hello
              end
            RUBY
          end
        end

        context 'with no parentheses and many args' do
          it 'registers an offense' do
            expect_offense(<<~RUBY)
              ->   hello, user  do
              ^^ Use the `lambda` method for multiline lambdas.
                puts hello
              end
            RUBY

            expect_correction(<<~RUBY)
              lambda do |hello, user|
                puts hello
              end
            RUBY
          end
        end
      end
    end

    context 'when calling a lambda method without a block' do
      it 'does not register an offense' do
        expect_no_offenses('l = lambda.test')
      end
    end

    context 'with a multiline lambda literal as an argument' do
      it 'registers an offense' do
        expect_offense(<<~RUBY)
          has_many :kittens, -> do
                             ^^ Use the `lambda` method for multiline lambdas.
            where(cats: Cat.young.where_values_hash)
          end, source: cats
        RUBY

        expect_correction(<<~RUBY)
          has_many :kittens, lambda {
            where(cats: Cat.young.where_values_hash)
          }, source: cats
        RUBY
      end
    end

    context 'with a multiline lambda literal with `rescue` as an argument' do
      it 'does not register an offense' do
        expect_no_offenses(<<~RUBY)
          do_something :foo, ->(x) do
            x.bar
          rescue
            nil
          end
        RUBY
      end
    end

    context 'with a multiline lambda literal with `ensure` as an argument' do
      it 'does not register an offense' do
        expect_no_offenses(<<~RUBY)
          do_something :foo, ->(x) do
            x.bar
          ensure
            x.baz
          end
        RUBY
      end
    end

    context 'with a multiline lambda literal with a modifier `rescue` as an argument' do
      it 'registers an offense' do
        expect_offense(<<~RUBY)
          do_something :foo, ->(x) do
                             ^^ Use the `lambda` method for multiline lambdas.
            x.bar rescue nil
          end
        RUBY

        expect_correction(<<~RUBY)
          do_something :foo, lambda { |x|
            x.bar rescue nil
          }
        RUBY
      end
    end

    context 'with a multiline lambda literal with `rescue` as a parenthesized argument' do
      it 'registers an offense' do
        expect_offense(<<~RUBY)
          do_something(:foo, ->(x) do
                             ^^ Use the `lambda` method for multiline lambdas.
            x.bar
          rescue
            nil
          end)
        RUBY

        expect_correction(<<~RUBY)
          do_something(:foo, lambda do |x|
            x.bar
          rescue
            nil
          end)
        RUBY
      end
    end

    context 'with a multiline braces lambda literal as a keyword argument' do
      it 'registers an offense' do
        expect_offense(<<~RUBY)
          has_many opt: -> do
                        ^^ Use the `lambda` method for multiline lambdas.
            where(cats: Cat.young.where_values_hash)
          end
        RUBY

        expect_correction(<<~RUBY)
          has_many opt: lambda {
            where(cats: Cat.young.where_values_hash)
          }
        RUBY
      end
    end

    context 'with a multiline do-end lambda literal as a keyword argument' do
      it 'registers an offense' do
        expect_offense(<<~RUBY)
          has_many opt: -> {
                        ^^ Use the `lambda` method for multiline lambdas.
            where(cats: Cat.young.where_values_hash)
          }
        RUBY

        expect_correction(<<~RUBY)
          has_many opt: lambda {
            where(cats: Cat.young.where_values_hash)
          }
        RUBY
      end
    end

    context 'with a multiline do-end lambda as a parenthesized kwarg' do
      it 'registers an offense' do
        expect_offense(<<~RUBY)
          has_many(
            opt: -> do
                 ^^ Use the `lambda` method for multiline lambdas.
              where(cats: Cat.young.where_values_hash)
            end
          )
        RUBY

        expect_correction(<<~RUBY)
          has_many(
            opt: lambda do
              where(cats: Cat.young.where_values_hash)
            end
          )
        RUBY
      end
    end
  end

  context 'when using safe navigation operator', :ruby23 do
    it 'does not break' do
      expect_no_offenses(<<~RUBY)
        foo&.bar do |_|
          baz
        end
      RUBY
    end
  end
end
