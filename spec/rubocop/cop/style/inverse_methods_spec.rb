# frozen_string_literal: true

RSpec.describe RuboCop::Cop::Style::InverseMethods, :config do
  let(:config) do
    RuboCop::Config.new(
      'Style/InverseMethods' => {
        'InverseMethods' => {
          any?: :none?,
          even?: :odd?,
          present?: :blank?,
          include?: :exclude?,
          :== => :!=,
          :=~ => :!~,
          :< => :>=,
          :> => :<=
        },
        'InverseBlocks' => {
          select: :reject,
          select!: :reject!
        }
      }
    )
  end

  it 'registers an offense for calling !.none? with a symbol proc' do
    expect_offense(<<~RUBY)
      !foo.none?(&:even?)
      ^^^^^^^^^^^^^^^^^^^ Use `any?` instead of inverting `none?`.
    RUBY

    expect_correction(<<~RUBY)
      foo.any?(&:even?)
    RUBY
  end

  it 'does not register an offense for safe navigation calling !.none? with a symbol proc' do
    expect_no_offenses(<<~RUBY)
      !foo&.none?(&:even?)
    RUBY
  end

  it 'registers an offense for calling !.none? with a block' do
    expect_offense(<<~RUBY)
      !foo.none? { |f| f.even? }
      ^^^^^^^^^^^^^^^^^^^^^^^^^^ Use `any?` instead of inverting `none?`.
    RUBY

    expect_correction(<<~RUBY)
      foo.any? { |f| f.even? }
    RUBY
  end

  it 'does not register an offense for safe navigation calling !.none? with a block' do
    expect_no_offenses(<<~RUBY)
      !foo&.none? { |f| f.even? }
    RUBY
  end

  context 'Ruby 2.7', :ruby27 do
    it 'registers an offense for calling !.none? with a numblock' do
      expect_offense(<<~RUBY)
        !foo.none? { _1.even? }
        ^^^^^^^^^^^^^^^^^^^^^^^ Use `any?` instead of inverting `none?`.
      RUBY

      expect_correction(<<~RUBY)
        foo.any? { _1.even? }
      RUBY
    end
  end

  context 'Ruby 3.4', :ruby34 do
    it 'registers an offense for calling !.none? with an itblock' do
      expect_offense(<<~RUBY)
        !foo.none? { it.even? }
        ^^^^^^^^^^^^^^^^^^^^^^^ Use `any?` instead of inverting `none?`.
      RUBY

      expect_correction(<<~RUBY)
        foo.any? { it.even? }
      RUBY
    end
  end

  it 'registers an offense for calling !.any? inside parens' do
    expect_offense(<<~RUBY)
      !(foo.any? &:working?)
      ^^^^^^^^^^^^^^^^^^^^^^ Use `none?` instead of inverting `any?`.
    RUBY

    expect_correction(<<~RUBY)
      foo.none? &:working?
    RUBY
  end

  it 'removes nested parentheses around a comparison negated with `not`' do
    expect_offense(<<~RUBY)
      not((a == b))
      ^^^^^^^^^^^^^ Use `!=` instead of inverting `==`.
    RUBY

    expect_correction(<<~RUBY)
      a != b
    RUBY
  end

  it 'keeps the comma after a multiline comparison negated with `not`' do
    expect_offense(<<~RUBY)
      foo(not(
          ^^^^ Use `!=` instead of inverting `==`.
        a == b
      ), 1)
    RUBY

    expect_correction(<<~RUBY)
      foo(a != b, 1)
    RUBY
  end

  it 'removes both parentheses from a simple call negated with `not` in an argument list' do
    expect_offense(<<~RUBY)
      foo(not(rows.any?), 1)
          ^^^^^^^^^^^^^^ Use `none?` instead of inverting `any?`.
    RUBY

    expect_correction(<<~RUBY)
      foo(rows.none?, 1)
    RUBY
  end

  it 'does not promote an inline encoding comment to a magic comment' do
    expect_offense(<<~RUBY)
      ! # encoding: US-ASCII
      ^^^^^^^^^^^^^^^^^^^^^^ Use `none?` instead of inverting `any?`.
        (rows.any? 'é')
    RUBY

    expect_no_corrections
  end

  it 'preserves a comment before a parenthesized comparison' do
    expect_offense(<<~RUBY)
      x = !( # note
          ^^^^^^^^^ Use `!=` instead of inverting `==`.
        a == b)
    RUBY

    expect_correction(<<~RUBY)
      x = ( # note
        a != b)
    RUBY
  end

  it 'preserves a trailing comment inside the parentheses of `not`' do
    expect_offense(<<~RUBY)
      foo(not(a == b # note
          ^^^^^^^^^^^^^^^^^ Use `!=` instead of inverting `==`.
      ), 1)
    RUBY

    expect_correction(<<~RUBY)
      foo((a != b # note
      ), 1)
    RUBY
  end

  it 'keeps a heredoc body before the closing parenthesis' do
    expect_offense(<<~RUBY)
      !(a == <<~TEXT
      ^^^^^^^^^^^^^^ Use `!=` instead of inverting `==`.
        text
      TEXT
      )
    RUBY

    expect_correction(<<~RUBY)
      (a != <<~TEXT
        text
      TEXT
      )
    RUBY
  end

  it 'removes parentheses containing only whitespace around a comparison' do
    expect_offense(<<~RUBY)
      x = !(
          ^^ Use `!=` instead of inverting `==`.
        a == b
      )
    RUBY

    expect_correction(<<~RUBY)
      x = a != b
    RUBY
  end

  it 'keeps a command call separate from the following argument' do
    expect_offense(<<~RUBY)
      publish(!(rows.any? pattern), after)
              ^^^^^^^^^^^^^^^^^^^^ Use `none?` instead of inverting `any?`.
    RUBY

    expect_correction(<<~RUBY)
      publish((rows.none? pattern), after)
    RUBY
  end

  it 'keeps the block pass on a command call negated with `not`' do
    expect_offense(<<~RUBY)
      publish(not(rows.any? &:ready?), after)
              ^^^^^^^^^^^^^^^^^^^^^^^ Use `none?` instead of inverting `any?`.
    RUBY

    expect_correction(<<~RUBY)
      publish((rows.none? &:ready?), after)
    RUBY
  end

  it 'removes parentheses around a command call used as a statement' do
    expect_offense(<<~RUBY)
      def available?
        !(rows.any? pattern)
        ^^^^^^^^^^^^^^^^^^^^ Use `none?` instead of inverting `any?`.
      end
      items.each { !(rows.any? pattern) }
                   ^^^^^^^^^^^^^^^^^^^^ Use `none?` instead of inverting `any?`.
      available = !(rows.any? pattern)
                  ^^^^^^^^^^^^^^^^^^^^ Use `none?` instead of inverting `any?`.
    RUBY

    expect_correction(<<~RUBY)
      def available?
        rows.none? pattern
      end
      items.each { rows.none? pattern }
      available = rows.none? pattern
    RUBY
  end

  it 'removes parentheses around a command call used as an if or while condition' do
    expect_offense(<<~RUBY)
      if !(rows.any? pattern)
         ^^^^^^^^^^^^^^^^^^^^ Use `none?` instead of inverting `any?`.
        publish
      end
      while !(rows.any? pattern)
            ^^^^^^^^^^^^^^^^^^^^ Use `none?` instead of inverting `any?`.
        refresh
      end
    RUBY

    expect_correction(<<~RUBY)
      if rows.none? pattern
        publish
      end
      while rows.none? pattern
        refresh
      end
    RUBY
  end

  it 'keeps parentheses around a command assigned inside an argument list' do
    expect_offense(<<~RUBY)
      publish(available = !(rows.any? pattern), after)
                          ^^^^^^^^^^^^^^^^^^^^ Use `none?` instead of inverting `any?`.
    RUBY

    expect_correction(<<~RUBY)
      publish(available = (rows.none? pattern), after)
    RUBY
  end

  it 'keeps parentheses around a command call used as a ternary condition' do
    expect_offense(<<~RUBY)
      !(rows.any? pattern) ? publish : skip
      ^^^^^^^^^^^^^^^^^^^^ Use `none?` instead of inverting `any?`.
    RUBY

    expect_correction(<<~RUBY)
      (rows.none? pattern) ? publish : skip
    RUBY
  end

  it 'removes the parentheses from a standalone command call negated with `not`' do
    expect_offense(<<~RUBY)
      not(rows.any? pattern)
      ^^^^^^^^^^^^^^^^^^^^^^ Use `none?` instead of inverting `any?`.
    RUBY

    expect_correction(<<~RUBY)
      rows.none? pattern
    RUBY
  end

  it 'registers an offense and keeps the parentheses for an inverted operator as an operand of an operator' do
    expect_offense(<<~RUBY)
      foo != !(bar == baz)
             ^^^^^^^^^^^^^ Use `!=` instead of inverting `==`.
    RUBY

    expect_correction(<<~RUBY)
      foo != (bar != baz)
    RUBY
  end

  it 'registers an offense and keeps the parentheses for `not` with parentheses as an operand of an operator' do
    expect_offense(<<~RUBY)
      foo != not(bar == baz)
             ^^^^^^^^^^^^^^^ Use `!=` instead of inverting `==`.
    RUBY

    expect_correction(<<~RUBY)
      foo != (bar != baz)
    RUBY
  end

  it 'registers an offense and keeps the parentheses for an inverted operator as an operand of an arithmetic operator' do
    expect_offense(<<~RUBY)
      foo + !(bar < baz)
            ^^^^^^^^^^^^ Use `>=` instead of inverting `<`.
    RUBY

    expect_correction(<<~RUBY)
      foo + (bar >= baz)
    RUBY
  end

  it 'registers an offense and removes the parentheses for an inverted operator as an element reference index' do
    expect_offense(<<~RUBY)
      foo[!(bar == baz)]
          ^^^^^^^^^^^^^ Use `!=` instead of inverting `==`.
    RUBY

    expect_correction(<<~RUBY)
      foo[bar != baz]
    RUBY
  end

  it 'registers an offense and removes the parentheses for an inverted operator as a method argument' do
    expect_offense(<<~RUBY)
      do_something(!(bar == baz))
                   ^^^^^^^^^^^^^ Use `!=` instead of inverting `==`.
    RUBY

    expect_correction(<<~RUBY)
      do_something(bar != baz)
    RUBY
  end

  it 'does not register an offense for safe navigation calling !.any? inside parens' do
    expect_no_offenses(<<~RUBY)
      !(foo&.any? &:working?)
    RUBY
  end

  it 'does not register an offense when `!` is called as a method' do
    expect_no_offenses(<<~RUBY)
      2.even?.!
      2.even?::!
    RUBY
  end

  it 'allows a method call without a not' do
    expect_no_offenses('foo.none?')
  end

  it 'allows an inverse method when double negation is used' do
    expect_no_offenses('!!(string =~ /^\w+$/)')
  end

  it 'allows an inverse method with a block when double negation is used' do
    expect_no_offenses('!!foo.reject { |e| !e }')
  end

  it 'allows an inverse method in a block with next' do
    expect_no_offenses(<<~RUBY)
      class TestClass
        def test_method
          [1, 2, 3, 4].select do |number|
            next if number == 4

            number != 2
          end
        end
      end
    RUBY
  end

  shared_examples 'all variable types' do |variable|
    it "registers an offense for calling !#{variable}.none?" do
      expect_offense(<<~RUBY, variable: variable)
        !%{variable}.none?
        ^^{variable}^^^^^^ Use `any?` instead of inverting `none?`.
      RUBY

      expect_correction(<<~RUBY)
        #{variable}.any?
      RUBY
    end

    it "registers an offense for calling not #{variable}.none?" do
      expect_offense(<<~RUBY, variable: variable)
        not %{variable}.none?
        ^^^^^{variable}^^^^^^ Use `any?` instead of inverting `none?`.
      RUBY

      expect_correction(<<~RUBY)
        #{variable}.any?
      RUBY
    end
  end

  it_behaves_like 'all variable types', 'foo'
  it_behaves_like 'all variable types', '$foo'
  it_behaves_like 'all variable types', '@foo'
  it_behaves_like 'all variable types', '@@foo'
  it_behaves_like 'all variable types', 'FOO'
  it_behaves_like 'all variable types', 'FOO::BAR'
  it_behaves_like 'all variable types', 'foo["bar"]'
  it_behaves_like 'all variable types', 'foo.bar'

  { any?: :none?,
    even?: :odd?,
    present?: :blank?,
    include?: :exclude?,
    none?: :any?,
    odd?: :even?,
    blank?: :present?,
    exclude?: :include? }.each do |method, inverse|
    it "registers an offense for !foo.#{method}" do
      expect_offense(<<~RUBY, method: method)
        !foo.%{method}
        ^^^^^^{method} Use `#{inverse}` instead of inverting `#{method}`.
      RUBY

      expect_correction(<<~RUBY)
        foo.#{inverse}
      RUBY
    end
  end

  { :== => :!=,
    :!= => :==,
    :=~ => :!~,
    :!~ => :=~,
    :< => :>=,
    :> => :<= }.each do |method, inverse|
    it "registers an offense for !(foo #{method} bar)" do
      expect_offense(<<~RUBY, method: method)
        !(foo %{method} bar)
        ^^^^^^^{method}^^^^^ Use `#{inverse}` instead of inverting `#{method}`.
      RUBY

      expect_correction(<<~RUBY)
        foo #{inverse} bar
      RUBY
    end

    it "registers an offense for not (foo #{method} bar)" do
      expect_offense(<<~RUBY, method: method)
        not (foo %{method} bar)
        ^^^^^^^^^^{method}^^^^^ Use `#{inverse}` instead of inverting `#{method}`.
      RUBY

      expect_correction(<<~RUBY)
        foo #{inverse} bar
      RUBY
    end
  end

  it 'allows using `any?` method with safe navigation operator' do
    expect_no_offenses(<<~RUBY)
      !nullable&.any?(&:odd)
    RUBY
  end

  it 'allows using `none?` method with safe navigation operator' do
    expect_no_offenses(<<~RUBY)
      !nullable&.none?(&:odd)
    RUBY
  end

  it 'allows comparing for relational comparison operator (`<`) with safe navigation operator' do
    expect_no_offenses(<<~RUBY)
      !nullable&.<(0)
    RUBY
  end

  it 'allows comparing for relational comparison operator (`<=`) with safe navigation operator' do
    expect_no_offenses(<<~RUBY)
      !nullable&.<=(0)
    RUBY
  end

  it 'allows comparing for relational comparison operator (`>`) with safe navigation operator' do
    expect_no_offenses(<<~RUBY)
      !nullable&.>(0)
    RUBY
  end

  it 'allows comparing for relational comparison operator (`>=`) with safe navigation operator' do
    expect_no_offenses(<<~RUBY)
      !nullable&.>=(0)
    RUBY
  end

  it 'allows comparing camel case constants on the right' do
    expect_no_offenses(<<~RUBY)
      klass = self.class
      !(klass < BaseClass)
    RUBY
  end

  it 'allows comparing camel case constants on the left' do
    expect_no_offenses(<<~RUBY)
      klass = self.class
      !(BaseClass < klass)
    RUBY
  end

  it 'allows comparing the class of an object' do
    expect_no_offenses('!(foo.class < bar)')
  end

  it 'allows comparing the class of an object with safe navigation' do
    expect_no_offenses('!(foo&.class < bar)')
  end

  it 'allows comparing a superclass' do
    expect_no_offenses('!(model.superclass <= included_module)')
  end

  it 'allows comparing a singleton class' do
    expect_no_offenses('!(foo.singleton_class >= bar)')
  end

  it 'allows comparing with a superclass on the right' do
    expect_no_offenses('!(included_module >= model.superclass)')
  end

  it 'allows comparing a superclass next to a plain comparison' do
    expect_no_offenses(<<~RUBY)
      model <= included_module && !(model.superclass <= included_module)
    RUBY
  end

  it 'registers an offense for comparing the result of a `class` method with arguments' do
    expect_offense(<<~RUBY)
      !(foo.class(1) < bar)
      ^^^^^^^^^^^^^^^^^^^^^ Use `>=` instead of inverting `<`.
    RUBY

    expect_correction(<<~RUBY)
      foo.class(1) >= bar
    RUBY
  end

  it 'registers an offense for an inverted `==` with a superclass' do
    expect_offense(<<~RUBY)
      !(model.superclass == included_module)
      ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use `!=` instead of inverting `==`.
    RUBY

    expect_correction(<<~RUBY)
      model.superclass != included_module
    RUBY
  end

  it 'registers an offense for comparing snake case constants on the right' do
    expect_offense(<<~RUBY)
      klass = self.class
      !(klass < FOO_BAR)
      ^^^^^^^^^^^^^^^^^^ Use `>=` instead of inverting `<`.
    RUBY

    expect_correction(<<~RUBY)
      klass = self.class
      klass >= FOO_BAR
    RUBY
  end

  it 'registers an offense for comparing snake case constants on the left' do
    expect_offense(<<~RUBY)
      klass = self.class
      !(FOO_BAR < klass)
      ^^^^^^^^^^^^^^^^^^ Use `>=` instead of inverting `<`.
    RUBY

    expect_correction(<<~RUBY)
      klass = self.class
      FOO_BAR >= klass
    RUBY
  end

  context 'inverse blocks' do
    { select: :reject,
      reject: :select,
      select!: :reject!,
      reject!: :select! }.each do |method, inverse|
      it "registers an offense for foo.#{method} { |e| !e }" do
        expect_offense(<<~RUBY, method: method)
          foo.%{method} { |e| !e }
          ^^^^^{method}^^^^^^^^^^^ Use `#{inverse}` instead of inverting `#{method}`.
        RUBY

        expect_correction(<<~RUBY)
          foo.#{inverse} { |e| e }
        RUBY
      end

      it "registers an offense for foo&.#{method} { |e| !e }" do
        expect_offense(<<~RUBY, method: method)
          foo&.%{method} { |e| !e }
          ^^^^^^{method}^^^^^^^^^^^ Use `#{inverse}` instead of inverting `#{method}`.
        RUBY

        expect_correction(<<~RUBY)
          foo&.#{inverse} { |e| e }
        RUBY
      end

      it 'registers an offense for a multiline method call where the last method is inverted' do
        expect_offense(<<~RUBY, method: method)
          foo.%{method} do |e|
          ^^^^^{method}^^^^^^^ Use `#{inverse}` instead of inverting `#{method}`.
            something
            !e.bar
          end
        RUBY

        expect_correction(<<~RUBY)
          foo.#{inverse} do |e|
            something
            e.bar
          end
        RUBY
      end

      it 'registers an offense for a multiline safe navigation method call where the last method is inverted' do
        expect_offense(<<~RUBY, method: method)
          foo&.%{method} do |e|
          ^^^^^^{method}^^^^^^^ Use `#{inverse}` instead of inverting `#{method}`.
            something
            e&.bar&.!
          end
        RUBY

        expect_correction(<<~RUBY)
          foo&.#{inverse} do |e|
            something
            e&.bar
          end
        RUBY
      end

      it 'registers an offense for an inverted equality block' do
        expect_offense(<<~RUBY, method: method)
          foo.%{method} { |e| e != 2 }
          ^^^^^{method}^^^^^^^^^^^^^^^ Use `#{inverse}` instead of inverting `#{method}`.
        RUBY

        expect_correction(<<~RUBY)
          foo.#{inverse} { |e| e == 2 }
        RUBY
      end

      it 'registers an offense for a multiline inverted equality block' do
        expect_offense(<<~RUBY, method: method)
          foo.%{method} do |e|
          ^^^^^{method}^^^^^^^ Use `#{inverse}` instead of inverting `#{method}`.
            something
            something_else
            e != 2
          end
        RUBY

        expect_correction(<<~RUBY)
          foo.#{inverse} do |e|
            something
            something_else
            e == 2
          end
        RUBY
      end

      it 'registers a single offense for nested inverse method calls' do
        expect_offense(<<~RUBY, method: method)
          y.%{method} { |key, _value| !(key =~ /c\\d/) }
          ^^^{method}^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use `#{inverse}` instead of inverting `#{method}`.
        RUBY

        expect_correction(<<~RUBY)
          y.#{inverse} { |key, _value| (key =~ /c\\d/) }
        RUBY
      end

      it 'corrects an inverted method call' do
        expect_offense(<<~RUBY, method: method)
          foo.%{method} { |e| !e.bar? }
          ^^^^^{method}^^^^^^^^^^^^^^^^ Use `#{inverse}` instead of inverting `#{method}`.
        RUBY

        expect_correction(<<~RUBY)
          foo.#{inverse} { |e| e.bar? }
        RUBY
      end

      it 'corrects an inverted method call when using `BasicObject#!`' do
        expect_offense(<<~RUBY, method: method)
          foo.%{method} { |e| e.bar?.! }
          ^^^^^{method}^^^^^^^^^^^^^^^^^ Use `#{inverse}` instead of inverting `#{method}`.
        RUBY

        expect_correction(<<~RUBY)
          foo.#{inverse} { |e| e.bar? }
        RUBY
      end

      it 'corrects an inverted safe navigation method call when using `BasicObject#!`' do
        expect_offense(<<~RUBY, method: method)
          foo&.%{method} { |e| e&.bar?&.! }
          ^^^^^^{method}^^^^^^^^^^^^^^^^^^^ Use `#{inverse}` instead of inverting `#{method}`.
        RUBY

        expect_correction(<<~RUBY)
          foo&.#{inverse} { |e| e&.bar? }
        RUBY
      end

      it 'corrects an inverted method call when using `BasicObject#!` with spaces before the method call' do
        expect_offense(<<~RUBY, method: method)
          foo.%{method} { |e| e.bar?.  ! }
          ^^^^^{method}^^^^^^^^^^^^^^^^^^^ Use `#{inverse}` instead of inverting `#{method}`.
        RUBY

        expect_correction(<<~RUBY)
          foo.#{inverse} { |e| e.bar? }
        RUBY
      end

      it 'corrects a complex inverted method call' do
        expect_offense(<<~RUBY, method: method)
          puts 1 if !foo.%{method} { |e| !e.bar? }
                     ^^^^^{method}^^^^^^^^^^^^^^^^ Use `#{inverse}` instead of inverting `#{method}`.
        RUBY

        expect_correction(<<~RUBY)
          puts 1 if !foo.#{inverse} { |e| e.bar? }
        RUBY
      end

      it 'corrects an inverted do end method call' do
        expect_offense(<<~RUBY, method: method)
          foo.%{method} do |e|
          ^^^^^{method}^^^^^^^ Use `#{inverse}` instead of inverting `#{method}`.
            !e.bar
          end
        RUBY

        expect_correction(<<~RUBY)
          foo.#{inverse} do |e|
            e.bar
          end
        RUBY
      end
    end
  end
end
