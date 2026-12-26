# frozen_string_literal: true

RSpec.describe RuboCop::Cop::Style::DefWithParentheses, :config do
  it 'reports an offense for def with empty parens' do
    expect_offense(<<~RUBY)
      def func()
              ^^ Omit the parentheses in defs when the method doesn't accept any arguments.
      end
    RUBY

    expect_correction(<<~RUBY)
      def func
      end
    RUBY
  end

  it 'accepts empty parens containing a comment' do
    expect_no_offenses(<<~RUBY)
      def refresh(
        # Uses the active account.
      )
        load_cache
      end
    RUBY
  end

  it 'reports an offense when a comment follows the closing parenthesis' do
    expect_offense(<<~RUBY)
      def refresh() # Uses the active account.
                 ^^ Omit the parentheses in defs when the method doesn't accept any arguments.
        load_cache
      end
    RUBY

    expect_correction(<<~RUBY)
      def refresh # Uses the active account.
        load_cache
      end
    RUBY
  end

  it 'reports an offense for class def with empty parens' do
    expect_offense(<<~RUBY)
      def Test.func()
                   ^^ Omit the parentheses in defs when the method doesn't accept any arguments.
        something
      end
    RUBY

    expect_correction(<<~RUBY)
      def Test.func
        something
      end
    RUBY
  end

  context 'Ruby >= 3.0', :ruby30 do
    it 'reports an offense for endless method definition with empty parens' do
      expect_offense(<<~RUBY)
        def foo() = do_something
               ^^ Omit the parentheses in defs when the method doesn't accept any arguments.
      RUBY

      expect_correction(<<~RUBY)
        def foo = do_something
      RUBY
    end

    it 'reports an offense for endless method definition with empty parens followed by a space before `=`' do
      expect_offense(<<~RUBY)
        def foo() =do_something
               ^^ Omit the parentheses in defs when the method doesn't accept any arguments.
      RUBY

      expect_correction(<<~RUBY)
        def foo =do_something
      RUBY
    end

    it 'does not register an offense for endless method definition with empty parens followed by no space before `=`' do
      expect_no_offenses(<<~RUBY)
        def foo()= do_something
      RUBY
    end

    it 'does not register an offense for endless method definition with empty parens followed by no spaces around `=`' do
      expect_no_offenses(<<~RUBY)
        def foo()=do_something
      RUBY
    end

    it 'does not register an offense for endless method definition with `=` on the next line' do
      expect_no_offenses(<<~RUBY)
        def foo()
          = do_something

        def self.bar()
          = do_something

        baz(def qux()
          = do_something)
      RUBY
    end

    it 'does not register an offense for endless method definition with a comment before `=`' do
      expect_no_offenses(<<~RUBY)
        def foo() # comment
          = do_something
      RUBY
    end

    it 'reports an offense for endless method definition with a line continuation before `=`' do
      expect_offense(<<~'RUBY')
        def foo() \
               ^^ Omit the parentheses in defs when the method doesn't accept any arguments.
          = do_something
      RUBY

      expect_correction(<<~'RUBY')
        def foo \
          = do_something
      RUBY
    end

    it 'reports an offense for endless method definition with multiline empty parens' do
      expect_offense(<<~RUBY)
        def foo(
               ^ Omit the parentheses in defs when the method doesn't accept any arguments.
        ) = do_something
      RUBY

      expect_correction(<<~RUBY)
        def foo = do_something
      RUBY
    end
  end

  it 'accepts def with arg and parens' do
    expect_no_offenses(<<~RUBY)
      def func(a)
      end
    RUBY
  end

  it 'accepts def without arguments' do
    expect_no_offenses(<<~RUBY)
      def func
      end
    RUBY
  end

  it 'accepts empty parentheses in one liners' do
    expect_no_offenses("def to_s() join '/' end")
  end

  it 'accepts empty parentheses when a multiline body starts on the signature line' do
    expect_no_offenses(<<~RUBY)
      def @model.options() super.merge(
        a: nil
      ) end
    RUBY
  end

  it 'reports an offense for empty parens on a single line with a semicolon' do
    expect_offense(<<~RUBY)
      def foo(); end
             ^^ Omit the parentheses in defs when the method doesn't accept any arguments.
    RUBY

    expect_correction(<<~RUBY)
      def foo; end
    RUBY
  end

  it 'reports an offense for empty parens on a single line with a body after a semicolon' do
    expect_offense(<<~RUBY)
      def foo(); bar; end
             ^^ Omit the parentheses in defs when the method doesn't accept any arguments.
    RUBY

    expect_correction(<<~RUBY)
      def foo; bar; end
    RUBY
  end
end
