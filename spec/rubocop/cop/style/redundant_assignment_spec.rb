# frozen_string_literal: true

RSpec.describe RuboCop::Cop::Style::RedundantAssignment, :config do
  it 'reports an offense for def ending with assignment and returning' do
    expect_offense(<<~RUBY)
      def func
        some_preceding_statements
        x = something
        ^^^^^^^^^^^^^ Redundant assignment before returning detected. Return the value directly.
        x
      end
    RUBY

    expect_correction(<<~RUBY)
      def func
        some_preceding_statements
        something
       #{trailing_whitespace}
      end
    RUBY
  end

  it 'adds brackets when autocorrecting multiple values' do
    expect_offense(<<~RUBY)
      def func
        x = first, second
        ^^^^^^^^^^^^^^^^^ Redundant assignment before returning detected. Return the value directly.
        x
      end
    RUBY

    expect_correction(<<~RUBY)
      def func
        [first, second]
       #{trailing_whitespace}
      end
    RUBY
  end

  it 'adds brackets when autocorrecting a splat' do
    expect_offense(<<~RUBY)
      def func
        x = *items
        ^^^^^^^^^^ Redundant assignment before returning detected. Return the value directly.
        x
      end
    RUBY

    expect_correction(<<~RUBY)
      def func
        [*items]
       #{trailing_whitespace}
      end
    RUBY
  end

  it 'does not add more brackets to an array that already has them' do
    expect_offense(<<~RUBY)
      def func
        x = %w[a b]
        ^^^^^^^^^^^ Redundant assignment before returning detected. Return the value directly.
        x
      end
    RUBY

    expect_correction(<<~RUBY)
      def func
        %w[a b]
       #{trailing_whitespace}
      end
    RUBY
  end

  context 'when inside begin-end body' do
    it 'registers an offense and autocorrects' do
      expect_offense(<<~RUBY)
        def func
          some_preceding_statements
          begin
            x = something
            ^^^^^^^^^^^^^ Redundant assignment before returning detected. Return the value directly.
            x
          end
        end
      RUBY

      expect_correction(<<~RUBY)
        def func
          some_preceding_statements
          begin
            something
           #{trailing_whitespace}
          end
        end
      RUBY
    end
  end

  context 'when rescue blocks present' do
    it 'registers an offense and autocorrects when inside function or rescue block' do
      expect_offense(<<~RUBY)
        def func
          1
          x = 2
          ^^^^^ Redundant assignment before returning detected. Return the value directly.
          x
        rescue SomeException
          3
          x = 4
          ^^^^^ Redundant assignment before returning detected. Return the value directly.
          x
        rescue AnotherException
          5
        end
      RUBY

      expect_correction(<<~RUBY)
        def func
          1
          2
         #{trailing_whitespace}
        rescue SomeException
          3
          4
         #{trailing_whitespace}
        rescue AnotherException
          5
        end
      RUBY
    end
  end

  it 'does not register an offense when ensure block present' do
    expect_no_offenses(<<~RUBY)
      def func
        1
        x = 2
        x
      ensure
        3
      end
    RUBY
  end

  context 'when inside an if-branch' do
    it 'registers an offense and autocorrects' do
      expect_offense(<<~RUBY)
        def func
          some_preceding_statements
          if x
            z = 1
            ^^^^^ Redundant assignment before returning detected. Return the value directly.
            z
          elsif y
            2
          else
            z = 3
            ^^^^^ Redundant assignment before returning detected. Return the value directly.
            z
          end
        end
      RUBY

      expect_correction(<<~RUBY)
        def func
          some_preceding_statements
          if x
            1
           #{trailing_whitespace}
          elsif y
            2
          else
            3
           #{trailing_whitespace}
          end
        end
      RUBY
    end
  end

  context 'when inside a when-branch' do
    it 'registers an offense and autocorrects' do
      expect_offense(<<~RUBY)
        def func
          some_preceding_statements
          case x
          when y
            res = 1
            ^^^^^^^ Redundant assignment before returning detected. Return the value directly.
            res
          when z
            2
          when q
          else
            res = 3
            ^^^^^^^ Redundant assignment before returning detected. Return the value directly.
            res
          end
        end
      RUBY

      expect_correction(<<~RUBY)
        def func
          some_preceding_statements
          case x
          when y
            1
           #{trailing_whitespace}
          when z
            2
          when q
          else
            3
           #{trailing_whitespace}
          end
        end
      RUBY
    end
  end

  it 'accepts empty when nodes' do
    expect_no_offenses(<<~RUBY)
      def func
        case x
        when y then 1
        when z # do nothing
        else
          3
        end
      end
    RUBY
  end

  context 'when inside an `in` branch' do
    it 'registers an offense and autocorrects' do
      expect_offense(<<~RUBY)
        def func
          some_preceding_statements
          case x
          in y
            res = 1
            ^^^^^^^ Redundant assignment before returning detected. Return the value directly.
            res
          in z
            2
          in q
          else
            res = 3
            ^^^^^^^ Redundant assignment before returning detected. Return the value directly.
            res
          end
        end
      RUBY

      expect_correction(<<~RUBY)
        def func
          some_preceding_statements
          case x
          in y
            1
           #{trailing_whitespace}
          in z
            2
          in q
          else
            3
           #{trailing_whitespace}
          end
        end
      RUBY
    end
  end

  it 'accepts empty `in` nodes' do
    expect_no_offenses(<<~RUBY)
      def func
        case x
        in y then 1
        in z # do nothing
        else
          3
        end
      end
    RUBY
  end

  it 'accepts empty method body' do
    expect_no_offenses(<<~RUBY)
      def func
      end
    RUBY
  end

  it 'accepts empty if body' do
    expect_no_offenses(<<~RUBY)
      def func
        if x
        elsif y
        else
        end
      end
    RUBY
  end

  it 'reports an offense for def ending with assignment and returning with comment in between, but does not autocorrect' do
    expect_offense(<<~RUBY)
      def func
        some_preceding_statements
        x = something
        ^^^^^^^^^^^^^ Redundant assignment before returning detected. Return the value directly.
        # something important about x
        x
      end
    RUBY

    expect_no_corrections
  end
end
