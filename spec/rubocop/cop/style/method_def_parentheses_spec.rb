# frozen_string_literal: true

RSpec.describe RuboCop::Cop::Style::MethodDefParentheses, :config do
  shared_examples 'no parentheses' do
    # common to require_no_parentheses and
    # require_no_parentheses_except_multiline
    it 'reports an offense for def with parameters with parens' do
      expect_offense(<<~RUBY)
        def func(a, b)
                ^^^^^^ Use def without parentheses.
        end
      RUBY

      expect_correction(<<~RUBY)
        def func a, b
        end
      RUBY
    end

    it 'accepts a def with parameters but no parens' do
      expect_no_offenses(<<~RUBY)
        def func a, b
        end
      RUBY
    end

    it 'reports an offense for opposite + correct' do
      expect_offense(<<~RUBY)
        def func(a, b)
                ^^^^^^ Use def without parentheses.
        end
        def func a, b
        end
      RUBY

      expect_correction(<<~RUBY)
        def func a, b
        end
        def func a, b
        end
      RUBY
    end

    it 'reports an offense for class def with parameters with parens' do
      expect_offense(<<~RUBY)
        def Test.func(a, b)
                     ^^^^^^ Use def without parentheses.
        end
      RUBY

      expect_correction(<<~RUBY)
        def Test.func a, b
        end
      RUBY
    end

    it 'accepts a class def with parameters with parens' do
      expect_no_offenses(<<~RUBY)
        def Test.func a, b
        end
      RUBY
    end

    it 'reports an offense for def with no args and parens' do
      expect_offense(<<~RUBY)
        def func()
                ^^ Use def without parentheses.
        end
      RUBY

      expect_correction(<<~RUBY)
        def func#{trailing_whitespace}
        end
      RUBY
    end

    it 'accepts def with no args and no parens' do
      expect_no_offenses(<<~RUBY)
        def func
        end
      RUBY
    end

    it 'auto-removes the parens for defs' do
      expect_offense(<<~RUBY)
        def self.test(param); end
                     ^^^^^^^ Use def without parentheses.
      RUBY

      expect_correction(<<~RUBY)
        def self.test param; end
      RUBY
    end

    it 'requires parens for forwarding', :ruby27 do
      expect_no_offenses(<<~RUBY)
        def foo(...)
          bar(...)
        end
      RUBY
    end

    it 'requires parens for anonymous block forwarding', :ruby31 do
      expect_no_offenses(<<~RUBY)
        def foo(&)
          bar(&)
        end
      RUBY
    end

    it 'requires parens for anonymous rest arguments forwarding', :ruby32 do
      expect_no_offenses(<<~RUBY)
        def foo(*)
          bar(*)
        end
      RUBY
    end

    it 'requires parens for anonymous keyword rest arguments forwarding', :ruby32 do
      expect_no_offenses(<<~RUBY)
        def foo(**)
          bar(**)
        end
      RUBY
    end

    it 'removes the parens for named rest arguments' do
      expect_offense(<<~RUBY)
        def foo(*rest)
               ^^^^^^^ Use def without parentheses.
        end
      RUBY

      expect_correction(<<~RUBY)
        def foo *rest
        end
      RUBY
    end

    it 'removes the parens for named keyword rest arguments' do
      expect_offense(<<~RUBY)
        def foo(**opts)
               ^^^^^^^^ Use def without parentheses.
        end
      RUBY

      expect_correction(<<~RUBY)
        def foo **opts
        end
      RUBY
    end

    context 'when parameters have a trailing comma', :ruby41, if: Prism::VERSION.to_i >= 2 do
      it 'accepts parens with a single-line trailing comma' do
        expect_no_offenses(<<~RUBY)
          def func(a, b,)
            a + b
          end
        RUBY
      end

      it 'accepts parens with a single parameter and trailing comma' do
        expect_no_offenses(<<~RUBY)
          def func(a,)
            a
          end
        RUBY
      end

      it 'accepts parens with a trailing comma followed by a comment' do
        expect_no_offenses(<<~RUBY)
          def func(a, b, # comment
          )
            a + b
          end
        RUBY
      end
    end

    it 'removes the parens when a default value has a trailing comma' do
      expect_offense(<<~RUBY)
        def func(a, b = [1, 2,])
                ^^^^^^^^^^^^^^^^ Use def without parentheses.
          a + b
        end
      RUBY

      expect_correction(<<~RUBY)
        def func a, b = [1, 2,]
          a + b
        end
      RUBY
    end

    it 'removes the parens when a trailing comment after parens ends with a comma' do
      expect_offense(<<~RUBY)
        def func(a, b) # x,
                ^^^^^^ Use def without parentheses.
          a + b
        end
      RUBY

      expect_correction(<<~RUBY)
        def func a, b # x,
          a + b
        end
      RUBY
    end
  end

  shared_examples 'endless methods' do
    context 'endless methods', :ruby30 do
      it 'accepts parens without args' do
        expect_no_offenses(<<~RUBY)
          def foo() = x
        RUBY
      end

      it 'accepts parens with args' do
        expect_no_offenses(<<~RUBY)
          def foo(x) = x
        RUBY
      end

      it 'accepts parens for method calls inside an endless method' do
        expect_no_offenses(<<~RUBY)
          def foo(x) = bar(x)
        RUBY
      end

      it 'accepts parens with `forward-arg`' do
        expect_no_offenses(<<~RUBY)
          def foo(...)= bar(...)
        RUBY
      end
    end
  end

  context 'require_parentheses' do
    let(:cop_config) { { 'EnforcedStyle' => 'require_parentheses' } }

    it_behaves_like 'endless methods'

    it 'reports an offense for def with parameters but no parens' do
      expect_offense(<<~RUBY)
        def func a, b
                 ^^^^ Use def with parentheses when there are parameters.
        end
      RUBY

      expect_correction(<<~RUBY)
        def func(a, b)
        end
      RUBY
    end

    it 'reports an offense for correct + opposite' do
      expect_offense(<<~RUBY)
        def func(a, b)
        end
        def func a, b
                 ^^^^ Use def with parentheses when there are parameters.
        end
      RUBY

      expect_correction(<<~RUBY)
        def func(a, b)
        end
        def func(a, b)
        end
      RUBY
    end

    it 'registers an offense when using rest arguments without parentheses' do
      expect_offense(<<~RUBY)
        def foo *args
                ^^^^^ Use def with parentheses when there are parameters.
        end
      RUBY

      expect_correction(<<~RUBY)
        def foo(*args)
        end
      RUBY
    end

    it 'registers an offense when using keyword rest arguments without parentheses' do
      expect_offense(<<~RUBY)
        def foo **opts
                ^^^^^^ Use def with parentheses when there are parameters.
        end
      RUBY

      expect_correction(<<~RUBY)
        def foo(**opts)
        end
      RUBY
    end

    it 'registers an offense when using block argument without parentheses' do
      expect_offense(<<~RUBY)
        def foo &block
                ^^^^^^ Use def with parentheses when there are parameters.
        end
      RUBY

      expect_correction(<<~RUBY)
        def foo(&block)
        end
      RUBY
    end

    it 'registers an offense when using forwarding arguments without parentheses', :ruby31 do
      expect_offense(<<~RUBY)
        def foo ...
                ^^^ Use def with parentheses when there are parameters.
          bar ...
        end
      RUBY
    end

    it 'reports an offense for class def with parameters but no parens' do
      expect_offense(<<~RUBY)
        def Test.func a, b
                      ^^^^ Use def with parentheses when there are parameters.
        end
      RUBY

      expect_correction(<<~RUBY)
        def Test.func(a, b)
        end
      RUBY
    end

    it 'accepts def with no args and no parens' do
      expect_no_offenses(<<~RUBY)
        def func
        end
      RUBY
    end

    it 'auto-adds required parens for a defs' do
      expect_offense(<<~RUBY)
        def self.test param; end
                      ^^^^^ Use def with parentheses when there are parameters.
      RUBY

      expect_correction(<<~RUBY)
        def self.test(param); end
      RUBY
    end

    it 'auto-adds required parens for a defs after a passing method' do
      expect_offense(<<~RUBY)
        def self.fine; end

        def self.test param; end
                      ^^^^^ Use def with parentheses when there are parameters.

        def self.test2 param; end
                       ^^^^^ Use def with parentheses when there are parameters.
      RUBY

      expect_correction(<<~RUBY)
        def self.fine; end

        def self.test(param); end

        def self.test2(param); end
      RUBY
    end

    it 'auto-adds required parens to argument lists on multiple lines' do
      expect_offense(<<~RUBY)
        def test one,
                 ^^^^ Use def with parentheses when there are parameters.
        two
        end
      RUBY

      expect_correction(<<~RUBY)
        def test(one,
        two)
        end
      RUBY
    end

    it 'auto-adds required parens when the parameters follow a line continuation' do
      expect_offense(<<~RUBY)
        def func \\
            a, b
            ^^^^ Use def with parentheses when there are parameters.
        end
      RUBY

      expect_correction(<<~RUBY)
        def func(
            a, b)
        end
      RUBY
    end

    it 'auto-adds required parens for a defs when the parameters follow a line continuation' do
      expect_offense(<<~RUBY)
        def self.func \\
            a, b
            ^^^^ Use def with parentheses when there are parameters.
        end
      RUBY

      expect_correction(<<~RUBY)
        def self.func(
            a, b)
        end
      RUBY
    end
  end

  context 'require_no_parentheses' do
    let(:cop_config) { { 'EnforcedStyle' => 'require_no_parentheses' } }

    it_behaves_like 'no parentheses'
    it_behaves_like 'endless methods'

    it 'requires parens when the parameters begin on a line below the method name' do
      expect_no_offenses(<<~RUBY)
        def func(
          a,
          b
        )
        end
      RUBY
    end

    it 'requires parens when the first parameter is a destructuring parameter' do
      expect_no_offenses(<<~RUBY)
        def func((a, b))
        end

        def func((a, b), c)
        end
      RUBY
    end

    it 'reports an offense when a destructuring parameter is not the first one' do
      expect_offense(<<~RUBY)
        def func(a, (b, c))
                ^^^^^^^^^^^ Use def without parentheses.
        end
      RUBY

      expect_correction(<<~RUBY)
        def func a, (b, c)
        end
      RUBY
    end

    it 'requires parens when a sole parameter begins on a line below the method name' do
      expect_no_offenses(<<~RUBY)
        def func(
          a
        )
        end
      RUBY
    end

    it 'reports an offense when the parameters begin on the method name line' do
      expect_offense(<<~RUBY)
        def func(a,
                ^^^ Use def without parentheses.
          b)
        end
      RUBY

      expect_correction(<<~RUBY)
        def func a,
          b
        end
      RUBY
    end

    it 'reports an offense and separates the parameters from a body on the same line' do
      expect_offense(<<~RUBY)
        def func(a, b) do_something(a, b) end
                ^^^^^^ Use def without parentheses.
      RUBY

      expect_correction(<<~RUBY)
        def func a, b; do_something(a, b) end
      RUBY
    end

    it 'reports an offense and separates the parameters from `end` on the same line' do
      expect_offense(<<~RUBY)
        def func(a) end
                ^^^ Use def without parentheses.
      RUBY

      expect_correction(<<~RUBY)
        def func a; end
      RUBY
    end

    it 'reports an offense and keeps a semicolon after the parameters' do
      expect_offense(<<~RUBY)
        def func(a); do_something(a); end
                ^^^ Use def without parentheses.
      RUBY

      expect_correction(<<~RUBY)
        def func a; do_something(a); end
      RUBY
    end
  end

  context 'require_no_parentheses_except_multiline' do
    let(:cop_config) { { 'EnforcedStyle' => 'require_no_parentheses_except_multiline' } }

    it_behaves_like 'endless methods'

    context 'when args are all on a single line' do
      it_behaves_like 'no parentheses'
    end

    context 'when args span multiple lines' do
      it 'auto-adds required parens to argument lists on multiple lines' do
        expect_offense(<<~RUBY)
          def test one,
                   ^^^^ Use def with parentheses when there are parameters.
          two
          end
        RUBY

        expect_correction(<<~RUBY)
          def test(one,
          two)
          end
        RUBY
      end

      it 'reports an offense for correct + opposite' do
        expect_offense(<<~RUBY)
          def func(a,
                   b)
          end
          def func a,
                   ^^ Use def with parentheses when there are parameters.
                   b
          end
        RUBY

        expect_correction(<<~RUBY)
          def func(a,
                   b)
          end
          def func(a,
                   b)
          end
        RUBY
      end

      it 'auto-adds required parens when the parameters follow a line continuation' do
        expect_offense(<<~RUBY)
          def func \\
              a,
              ^^ Use def with parentheses when there are parameters.
              b
          end
        RUBY

        expect_correction(<<~RUBY)
          def func(
              a,
              b)
          end
        RUBY
      end
    end
  end
end
