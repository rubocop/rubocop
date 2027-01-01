# frozen_string_literal: true

RSpec.describe RuboCop::Cop::Lint::UselessAssignment, :config do
  context 'when a variable is assigned and assigned again in a modifier condition' do
    it 'accepts with parentheses' do
      expect_no_offenses(<<~RUBY)
        a = nil
        puts a if (a = 123)
      RUBY
    end

    it 'accepts without parentheses' do
      expect_no_offenses(<<~RUBY)
        a = nil
        puts a unless a = 123
      RUBY
    end

    it 'accepts when the reassignment is nested in the condition expression' do
      expect_no_offenses(<<~RUBY)
        a = nil
        puts a if (a = 123) != 0
      RUBY
    end

    it 'accepts when the reference is inside string interpolation' do
      expect_no_offenses(<<~'RUBY')
        nerrs = 0
        raise "there were #{nerrs}" if (nerrs = get_nerrs) != 0
      RUBY
    end

    it 'still registers a useless assignment that follows the modifier' do
      expect_offense(<<~'RUBY')
        a = 0
        puts "x #{a}" if (a = 1) != 0
        a = 2
        ^ Useless assignment to variable - `a`.
      RUBY
    end

    it 'still registers an earlier assignment shadowed before the modifier' do
      expect_offense(<<~'RUBY')
        a = nil
        ^ Useless assignment to variable - `a`.
        a = 5
        puts "x #{a}" if (a = 123) != 0
      RUBY
    end

    it 'does not suppress a same-named variable in a different scope' do
      expect_offense(<<~'RUBY')
        a = nil
        ^ Useless assignment to variable - `a`.
        def foo
          a = 10
          puts "x #{a}" if (a = 1) != 0
        end
      RUBY
    end

    it 'still registers an earlier assignment when the reference follows the modifier' do
      expect_offense(<<~RUBY)
        x = 0
        ^ Useless assignment to variable - `x`.
        y = 1 if (x = 2) > 0
        puts x, y
      RUBY
    end
  end

  context 'when a variable is assigned and assigned again in a modifier loop condition' do
    it 'accepts with parentheses' do
      expect_no_offenses(<<~RUBY)
        a = nil
        puts a while (a = false)
      RUBY
    end

    it 'accepts without parentheses' do
      expect_no_offenses(<<~RUBY)
        a = nil
        puts a until a = true
      RUBY
    end
  end

  context 'when a variable is assigned and unreferenced in a method' do
    it 'registers an offense' do
      expect_offense(<<~RUBY)
        class SomeClass
          foo = 1
          puts foo
          def some_method
            foo = 2
            ^^^ Useless assignment to variable - `foo`.
            bar = 3
            puts bar
          end
        end
      RUBY

      expect_correction(<<~RUBY)
        class SomeClass
          foo = 1
          puts foo
          def some_method
            2
            bar = 3
            puts bar
          end
        end
      RUBY
    end
  end

  context 'when a variable is assigned and unreferenced ' \
          'in a singleton method defined with self keyword' do
    it 'registers an offense' do
      expect_offense(<<~RUBY)
        class SomeClass
          foo = 1
          puts foo
          def self.some_method
            foo = 2
            ^^^ Useless assignment to variable - `foo`.
            bar = 3
            puts bar
          end
        end
      RUBY

      expect_correction(<<~RUBY)
        class SomeClass
          foo = 1
          puts foo
          def self.some_method
            2
            bar = 3
            puts bar
          end
        end
      RUBY
    end
  end

  context 'when a variable is assigned and unreferenced ' \
          'in a singleton method defined with variable name' do
    it 'registers an offense' do
      expect_offense(<<~RUBY)
        1.times do
          foo = 1
          puts foo
          instance = Object.new
          def instance.some_method
            foo = 2
            ^^^ Useless assignment to variable - `foo`.
            bar = 3
            puts bar
          end
        end
      RUBY

      expect_correction(<<~RUBY)
        1.times do
          foo = 1
          puts foo
          instance = Object.new
          def instance.some_method
            2
            bar = 3
            puts bar
          end
        end
      RUBY
    end
  end

  context 'when a variable is assigned and unreferenced in a class' do
    it 'registers an offense' do
      expect_offense(<<~RUBY)
        1.times do
          foo = 1
          puts foo
          class SomeClass
            foo = 2
            ^^^ Useless assignment to variable - `foo`.
            bar = 3
            puts bar
          end
        end
      RUBY

      expect_correction(<<~RUBY)
        1.times do
          foo = 1
          puts foo
          class SomeClass
            2
            bar = 3
            puts bar
          end
        end
      RUBY
    end
  end

  context 'when a variable is assigned and unreferenced in a class ' \
          'subclassing another class stored in local variable' do
    it 'registers an offense' do
      expect_offense(<<~RUBY)
        1.times do
          foo = 1
          puts foo
          array_class = Array
          class SomeClass < array_class
            foo = 2
            ^^^ Useless assignment to variable - `foo`.
            bar = 3
            puts bar
          end
        end
      RUBY

      expect_correction(<<~RUBY)
        1.times do
          foo = 1
          puts foo
          array_class = Array
          class SomeClass < array_class
            2
            bar = 3
            puts bar
          end
        end
      RUBY
    end
  end

  context 'when a variable is assigned and unreferenced in a singleton class' do
    it 'registers an offense' do
      expect_offense(<<~RUBY)
        1.times do
          foo = 1
          puts foo
          instance = Object.new
          class << instance
            foo = 2
            ^^^ Useless assignment to variable - `foo`.
            bar = 3
            puts bar
          end
        end
      RUBY

      expect_correction(<<~RUBY)
        1.times do
          foo = 1
          puts foo
          instance = Object.new
          class << instance
            2
            bar = 3
            puts bar
          end
        end
      RUBY
    end
  end

  context 'when a variable is assigned and unreferenced in a module' do
    it 'registers an offense' do
      expect_offense(<<~RUBY)
        1.times do
          foo = 1
          puts foo
          module SomeModule
            foo = 2
            ^^^ Useless assignment to variable - `foo`.
            bar = 3
            puts bar
          end
        end
      RUBY

      expect_correction(<<~RUBY)
        1.times do
          foo = 1
          puts foo
          module SomeModule
            2
            bar = 3
            puts bar
          end
        end
      RUBY
    end
  end

  context 'when a variable is assigned and referenced when defining a module' do
    it 'does not register an offense' do
      expect_no_offenses(<<~RUBY)
        x = Object.new
        module x::Foo
        end
      RUBY
    end
  end

  context 'when a variable is assigned and unreferenced in `for`' do
    it 'registers an offense' do
      expect_offense(<<~RUBY)
        for item in items
            ^^^^ Useless assignment to variable - `item`. Did you mean `items`?
        end
      RUBY

      expect_correction(<<~RUBY)
        for _ in items
        end
      RUBY
    end
  end

  context 'when a variable is assigned before `for`' do
    it 'registers an offense when it is not referenced' do
      expect_offense(<<~RUBY)
        node = foo
        ^^^^ Useless assignment to variable - `node`.
        for node in bar
          return node if baz?
        end
      RUBY

      expect_correction(<<~RUBY)
        foo
        for node in bar
          return node if baz?
        end
      RUBY
    end

    it 'registers no offense when the variable is referenced in the collection' do
      expect_no_offenses(<<~RUBY)
        node = foo
        for node in node.children
          return node if bar?
        end
      RUBY
    end
  end

  context 'when a variable is assigned and unreferenced in `for` with multiple variables' do
    it 'registers an offense' do
      expect_offense(<<~RUBY)
        for i, j in items
               ^ Useless assignment to variable - `j`.
          do_something(i)
        end
      RUBY

      expect_correction(<<~RUBY)
        for i, _ in items
          do_something(i)
        end
      RUBY
    end
  end

  context 'when a variable is assigned and unreferenced in `for` with nested multiple variables' do
    it 'registers an offense' do
      expect_offense(<<~RUBY)
        for i, (j, k) in items
                   ^ Useless assignment to variable - `k`.
          do_something(i, j)
        end
      RUBY

      expect_correction(<<~RUBY)
        for i, (j, _) in items
          do_something(i, j)
        end
      RUBY
    end
  end

  context 'when a variable is assigned and referenced in `for`' do
    it 'does not register an offense' do
      expect_no_offenses(<<~RUBY)
        for item in items
          do_something(item)
        end
      RUBY
    end
  end

  context 'when a variable is assigned and unreferenced in top level' do
    it 'registers an offense' do
      expect_offense(<<~RUBY)
        foo = 1
        ^^^ Useless assignment to variable - `foo`.
        bar = 2
        puts bar
      RUBY

      expect_correction(<<~RUBY)
        1
        bar = 2
        puts bar
      RUBY
    end
  end

  context 'when a variable is assigned a list of values without brackets and unreferenced' do
    it 'registers an offense and corrects to an array literal' do
      expect_offense(<<~RUBY)
        foo = 1,
        ^^^ Useless assignment to variable - `foo`.
              2
      RUBY

      expect_correction(<<~RUBY)
        [1,
              2]
      RUBY
    end

    it 'registers an offense and corrects a splat to an array literal' do
      expect_offense(<<~RUBY)
        foo = *bar
        ^^^ Useless assignment to variable - `foo`.
      RUBY

      expect_correction(<<~RUBY)
        [*bar]
      RUBY
    end

    it 'registers an offense and keeps an array literal as is' do
      expect_offense(<<~RUBY)
        foo = [1, 2]
        ^^^ Useless assignment to variable - `foo`.
      RUBY

      expect_correction(<<~RUBY)
        [1, 2]
      RUBY
    end
  end

  context 'when a variable is assigned in the first argument of a method call without parentheses' do
    it 'registers an offense and parenthesizes an `if` value' do
      expect_offense(<<~RUBY)
        do_something foo = if bar
                     ^^^ Useless assignment to variable - `foo`.
          baz
        end
      RUBY

      expect_correction(<<~RUBY)
        do_something (if bar
          baz
        end)
      RUBY
    end

    it 'registers an offense and parenthesizes an `until` value' do
      expect_offense(<<~RUBY)
        obj.do_something foo = until bar
                         ^^^ Useless assignment to variable - `foo`.
          baz
        end
      RUBY

      expect_correction(<<~RUBY)
        obj.do_something (until bar
          baz
        end)
      RUBY
    end

    it 'registers an offense and parenthesizes a hash value with braces' do
      expect_offense(<<~RUBY)
        do_something foo = { bar: baz }
                     ^^^ Useless assignment to variable - `foo`.
      RUBY

      expect_correction(<<~RUBY)
        do_something ({ bar: baz })
      RUBY
    end

    it 'registers an offense and parenthesizes a value starting with a hash with braces' do
      expect_offense(<<~RUBY)
        do_something foo = { bar: baz }.merge(qux)
                     ^^^ Useless assignment to variable - `foo`.
      RUBY

      expect_correction(<<~RUBY)
        do_something ({ bar: baz }.merge(qux))
      RUBY
    end

    it 'registers an offense and parenthesizes a regexp value with slashes' do
      expect_offense(<<~RUBY)
        do_something foo = / bar/
                     ^^^ Useless assignment to variable - `foo`.
      RUBY

      expect_correction(<<~RUBY)
        do_something (/ bar/)
      RUBY
    end

    it 'registers an offense and parenthesizes a regexp value starting with `=`' do
      expect_offense(<<~RUBY)
        do_something foo = /=bar/
                     ^^^ Useless assignment to variable - `foo`.
      RUBY

      expect_correction(<<~RUBY)
        do_something (/=bar/)
      RUBY
    end

    it 'registers an offense and autocorrects a regexp value with slashes not followed by a space' do
      expect_offense(<<~RUBY)
        do_something foo = /bar/
                     ^^^ Useless assignment to variable - `foo`.
      RUBY

      expect_correction(<<~RUBY)
        do_something /bar/
      RUBY
    end

    it 'registers an offense and parenthesizes a unary minus value followed by a space' do
      expect_offense(<<~RUBY)
        do_something foo = - bar
                     ^^^ Useless assignment to variable - `foo`.
      RUBY

      expect_correction(<<~RUBY)
        do_something (- bar)
      RUBY
    end

    it 'registers an offense and autocorrects a unary minus value without a space' do
      expect_offense(<<~RUBY)
        do_something foo = -bar
                     ^^^ Useless assignment to variable - `foo`.
      RUBY

      expect_correction(<<~RUBY)
        do_something -bar
      RUBY
    end

    it 'registers an offense and parenthesizes a beginless range value', :ruby27 do
      expect_offense(<<~RUBY)
        do_something foo = ..bar
                     ^^^ Useless assignment to variable - `foo`.
      RUBY

      expect_correction(<<~RUBY)
        do_something (..bar)
      RUBY
    end

    it 'registers an offense and autocorrects a hash value with braces of `return`' do
      expect_offense(<<~RUBY)
        def some_method
          return foo = { bar: baz }
                 ^^^ Useless assignment to variable - `foo`.
        end
      RUBY

      expect_correction(<<~RUBY)
        def some_method
          return { bar: baz }
        end
      RUBY
    end

    it 'registers an offense and parenthesizes an `if` value of `return`' do
      expect_offense(<<~RUBY)
        def some_method
          return foo = if bar
                 ^^^ Useless assignment to variable - `foo`.
            baz
          end
        end
      RUBY

      expect_correction(<<~RUBY)
        def some_method
          return (if bar
            baz
          end)
        end
      RUBY
    end

    it 'registers an offense and autocorrects a value that is not ambiguous' do
      expect_offense(<<~RUBY)
        do_something foo = bar
                     ^^^ Useless assignment to variable - `foo`.
      RUBY

      expect_correction(<<~RUBY)
        do_something bar
      RUBY
    end

    it 'registers an offense and autocorrects an `if` value in the second argument' do
      expect_offense(<<~RUBY)
        do_something bar, foo = if baz
                          ^^^ Useless assignment to variable - `foo`.
          qux
        end
      RUBY

      expect_correction(<<~RUBY)
        do_something bar, if baz
          qux
        end
      RUBY
    end

    it 'registers an offense and autocorrects an `if` value in parentheses' do
      expect_offense(<<~RUBY)
        do_something(foo = if bar
                     ^^^ Useless assignment to variable - `foo`.
          baz
        end)
      RUBY

      expect_correction(<<~RUBY)
        do_something(if bar
          baz
        end)
      RUBY
    end
  end

  context 'when a variable is assigned the value of a modifier `rescue`' do
    it 'registers an offense and parenthesizes the value in the argument of a method call without parentheses' do
      expect_offense(<<~RUBY)
        do_something foo = bar rescue baz
                     ^^^ Useless assignment to variable - `foo`.
      RUBY

      expect_correction(<<~RUBY)
        do_something (bar rescue baz)
      RUBY
    end

    it 'registers an offense and parenthesizes the value in the argument of a method call with parentheses' do
      expect_offense(<<~RUBY)
        do_something(foo = bar rescue baz)
                     ^^^ Useless assignment to variable - `foo`.
      RUBY

      expect_correction(<<~RUBY)
        do_something((bar rescue baz))
      RUBY
    end

    it 'registers an offense and parenthesizes the value in a condition' do
      expect_offense(<<~RUBY)
        if foo = bar rescue baz
           ^^^ Useless assignment to variable - `foo`.
          qux
        end
      RUBY

      expect_correction(<<~RUBY)
        if (bar rescue baz)
          qux
        end
      RUBY
    end

    it 'registers an offense and does not parenthesize the value of a statement' do
      expect_offense(<<~RUBY)
        foo = bar rescue baz
        ^^^ Useless assignment to variable - `foo`.
      RUBY

      expect_correction(<<~RUBY)
        bar rescue baz
      RUBY
    end

    it 'registers an offense and does not parenthesize the value in a branch' do
      expect_offense(<<~RUBY)
        if qux
          foo = bar rescue baz
          ^^^ Useless assignment to variable - `foo`.
        end
      RUBY

      expect_correction(<<~RUBY)
        if qux
          bar rescue baz
        end
      RUBY
    end

    it 'registers an offense and does not parenthesize the value of another assignment' do
      expect_offense(<<~RUBY)
        qux = foo = bar rescue baz
              ^^^ Useless assignment to variable - `foo`.
        do_something(qux)
      RUBY

      expect_correction(<<~RUBY)
        qux = bar rescue baz
        do_something(qux)
      RUBY
    end
  end

  context 'when a variable is assigned with operator assignment in top level' do
    it 'registers an offense' do
      expect_offense(<<~RUBY)
        foo ||= 1
        ^^^ Useless assignment to variable - `foo`. Use `||` instead of `||=`.
      RUBY

      expect_no_corrections
    end
  end

  context 'when a variable is assigned with operator assignment in an argument of a top level method call with an empty block' do
    it 'registers an offense' do
      expect_offense(<<~RUBY)
        do_something foo ||= 1 do
                     ^^^ Useless assignment to variable - `foo`.
        end
      RUBY

      expect_no_corrections
    end
  end

  context 'when a variable is assigned with operator assignment in a default argument of an empty method' do
    it 'registers an offense' do
      expect_offense(<<~RUBY)
        def some_method(arg = (foo ||= 1)); end
                               ^^^ Useless assignment to variable - `foo`.
      RUBY

      expect_no_corrections
    end
  end

  context 'when a variable is first assigned with `&&=`' do
    it 'registers an offense but does not autocorrect (it would raise `NameError`)' do
      expect_offense(<<~RUBY)
        def foo
          bar &&= 1
          ^^^ Useless assignment to variable - `bar`. Use `&&` instead of `&&=`.
        end
      RUBY

      expect_no_corrections
    end
  end

  context 'when a variable is assigned multiple times but unreferenced' do
    it 'registers offenses for each assignment' do
      expect_offense(<<~RUBY)
        def some_method
          foo = 1
          ^^^ Useless assignment to variable - `foo`.
          bar = 2
          foo = 3
          ^^^ Useless assignment to variable - `foo`.
          puts bar
        end
      RUBY

      expect_correction(<<~RUBY)
        def some_method
          1
          bar = 2
          3
          puts bar
        end
      RUBY
    end
  end

  context 'when a referenced variable is reassigned but not re-referenced' do
    it 'registers an offense for the non-re-referenced assignment' do
      expect_offense(<<~RUBY)
        def some_method
          foo = 1
          puts foo
          foo = 3
          ^^^ Useless assignment to variable - `foo`.
        end
      RUBY

      expect_correction(<<~RUBY)
        def some_method
          foo = 1
          puts foo
          3
        end
      RUBY
    end
  end

  context 'when an unreferenced variable is reassigned and re-referenced' do
    it 'registers an offense for the unreferenced assignment' do
      expect_offense(<<~RUBY)
        def some_method
          foo = 1
          ^^^ Useless assignment to variable - `foo`.
          foo = 3
          puts foo
        end
      RUBY

      expect_correction(<<~RUBY)
        def some_method
          1
          foo = 3
          puts foo
        end
      RUBY
    end
  end

  context 'when an unreferenced variable is reassigned in a block' do
    it 'accepts' do
      expect_no_offenses(<<~RUBY)
        def const_name(node)
          const_names = []
          const_node = node

          loop do
            namespace_node, name = *const_node
            const_names << name
            break unless namespace_node
            break if namespace_node.type == :cbase
            const_node = namespace_node
          end

          const_names.reverse.join('::')
        end
      RUBY
    end
  end

  context 'when a referenced variable is reassigned in a block' do
    it 'accepts' do
      expect_no_offenses(<<~RUBY)
        def some_method
          foo = 1
          puts foo
          1.times do
            foo = 2
          end
        end
      RUBY
    end
  end

  context 'when a block local variable is declared but not assigned' do
    it 'accepts' do
      expect_no_offenses(<<~RUBY)
        1.times do |i; foo|
        end
      RUBY
    end
  end

  context 'when a block local variable is assigned and unreferenced' do
    it 'registers offenses for the assignment' do
      expect_offense(<<~RUBY)
        1.times do |i; foo|
          foo = 2
          ^^^ Useless assignment to variable - `foo`.
        end
      RUBY

      expect_correction(<<~RUBY)
        1.times do |i; foo|
          2
        end
      RUBY
    end

    it 'registers offenses for self assignment in numblock', :ruby27 do
      expect_offense(<<~RUBY)
        do_something { foo += _1 }
                       ^^^ Useless assignment to variable - `foo`. Use `+` instead of `+=`.
      RUBY

      expect_correction(<<~RUBY)
        do_something { foo + _1 }
      RUBY
    end

    it 'registers offenses for self assignment in itblock', :ruby34 do
      expect_offense(<<~RUBY)
        do_something { foo += it }
                       ^^^ Useless assignment to variable - `foo`. Use `+` instead of `+=`.
      RUBY

      expect_correction(<<~RUBY)
        do_something { foo + it }
      RUBY
    end
  end

  context 'when a variable is assigned with binary operator assignment and unreferenced' do
    it 'wraps a method call with arguments without parentheses' do
      expect_offense(<<~RUBY)
        def m0(foo)
          foo += bar baz
          ^^^ Useless assignment to variable - `foo`. Use `+` instead of `+=`.
        end

        def m1(foo)
          foo -= qux.quux baz
          ^^^ Useless assignment to variable - `foo`. Use `-` instead of `-=`.
        end

        def m2(foo)
          foo *= qux&.quux baz
          ^^^ Useless assignment to variable - `foo`. Use `*` instead of `*=`.
        end

        def m3(foo)
          foo += qux::quux baz
          ^^^ Useless assignment to variable - `foo`. Use `+` instead of `+=`.
        end

        def m4(foo)
          foo += bar baz, qux
          ^^^ Useless assignment to variable - `foo`. Use `+` instead of `+=`.
        end
      RUBY

      expect_correction(<<~RUBY)
        def m0(foo)
          foo + (bar baz)
        end

        def m1(foo)
          foo - (qux.quux baz)
        end

        def m2(foo)
          foo * (qux&.quux baz)
        end

        def m3(foo)
          foo + (qux::quux baz)
        end

        def m4(foo)
          foo + (bar baz, qux)
        end
      RUBY
    end

    it 'wraps `yield` and `super` with arguments without parentheses' do
      expect_offense(<<~RUBY)
        def m0(foo)
          foo += yield bar
          ^^^ Useless assignment to variable - `foo`. Use `+` instead of `+=`.
        end

        def m1(foo)
          foo *= super bar
          ^^^ Useless assignment to variable - `foo`. Use `*` instead of `*=`.
        end
      RUBY

      expect_correction(<<~RUBY)
        def m0(foo)
          foo + (yield bar)
        end

        def m1(foo)
          foo * (super bar)
        end
      RUBY
    end

    it 'wraps a value with a lower precedence than the operator' do
      expect_offense(<<~RUBY)
        def m0(foo)
          foo *= bar + baz
          ^^^ Useless assignment to variable - `foo`. Use `*` instead of `*=`.
        end

        def m1(foo)
          foo <<= bar << baz
          ^^^ Useless assignment to variable - `foo`. Use `<<` instead of `<<=`.
        end

        def m2(foo)
          foo += bar == baz
          ^^^ Useless assignment to variable - `foo`. Use `+` instead of `+=`.
        end

        def m3(foo)
          foo += bar && baz
          ^^^ Useless assignment to variable - `foo`. Use `+` instead of `+=`.
        end

        def m4(foo)
          foo += bar ? baz : qux
          ^^^ Useless assignment to variable - `foo`. Use `+` instead of `+=`.
        end

        def m5(foo)
          foo += bar..baz
          ^^^ Useless assignment to variable - `foo`. Use `+` instead of `+=`.
        end

        def m6(foo)
          foo += bar rescue baz
          ^^^ Useless assignment to variable - `foo`. Use `+` instead of `+=`.
        end

        def m7(foo)
          foo += not(bar)
          ^^^ Useless assignment to variable - `foo`. Use `+` instead of `+=`.
        end

        def m8(foo)
          foo += defined? bar
          ^^^ Useless assignment to variable - `foo`. Use `+` instead of `+=`.
        end

        def m9(foo)
          foo += bar =~ baz
          ^^^ Useless assignment to variable - `foo`. Use `+` instead of `+=`.
        end
      RUBY

      expect_correction(<<~RUBY)
        def m0(foo)
          foo * (bar + baz)
        end

        def m1(foo)
          foo << (bar << baz)
        end

        def m2(foo)
          foo + (bar == baz)
        end

        def m3(foo)
          foo + (bar && baz)
        end

        def m4(foo)
          foo + (bar ? baz : qux)
        end

        def m5(foo)
          foo + (bar..baz)
        end

        def m6(foo)
          foo + (bar rescue baz)
        end

        def m7(foo)
          foo + (not(bar))
        end

        def m8(foo)
          foo + (defined? bar)
        end

        def m9(foo)
          foo + (bar =~ baz)
        end
      RUBY
    end

    it 'does not wrap an assignment' do
      expect_offense(<<~RUBY)
        def m0(foo)
          foo += @bar = baz
          ^^^ Useless assignment to variable - `foo`. Use `+` instead of `+=`.
        end

        def m1(foo)
          foo += bar.baz = qux
          ^^^ Useless assignment to variable - `foo`. Use `+` instead of `+=`.
        end

        def m2(foo)
          foo += bar[baz] = qux
          ^^^ Useless assignment to variable - `foo`. Use `+` instead of `+=`.
        end

        def m3(foo)
          foo += @bar ||= baz
          ^^^ Useless assignment to variable - `foo`. Use `+` instead of `+=`.
        end
      RUBY

      expect_correction(<<~RUBY)
        def m0(foo)
          foo + @bar = baz
        end

        def m1(foo)
          foo + bar.baz = qux
        end

        def m2(foo)
          foo + bar[baz] = qux
        end

        def m3(foo)
          foo + @bar ||= baz
        end
      RUBY
    end

    it 'wraps an operator assignment that is corrected in the same pass' do
      expect_offense(<<~RUBY)
        def some_method(foo, bar)
          foo *= bar += baz
          ^^^ Useless assignment to variable - `foo`. Use `*` instead of `*=`.
                 ^^^ Useless assignment to variable - `bar`.
        end
      RUBY

      expect_correction(<<~RUBY)
        def some_method(foo, bar)
          foo * (bar + baz)
        end
      RUBY
    end

    it 'does not wrap a value that binds tighter than the operator' do
      expect_offense(<<~RUBY)
        def m0(foo)
          foo += bar
          ^^^ Useless assignment to variable - `foo`. Use `+` instead of `+=`.
        end

        def m2(foo)
          foo += bar(baz)
          ^^^ Useless assignment to variable - `foo`. Use `+` instead of `+=`.
        end

        def m4(foo)
          foo += bar[baz]
          ^^^ Useless assignment to variable - `foo`. Use `+` instead of `+=`.
        end

        def m5(foo)
          foo += -bar
          ^^^ Useless assignment to variable - `foo`. Use `+` instead of `+=`.
        end

        def m6(foo)
          foo += !bar
          ^^^ Useless assignment to variable - `foo`. Use `+` instead of `+=`.
        end

        def m7(foo)
          foo += bar { baz }
          ^^^ Useless assignment to variable - `foo`. Use `+` instead of `+=`.
        end

        def m8(foo)
          foo += -> { bar }
          ^^^ Useless assignment to variable - `foo`. Use `+` instead of `+=`.
        end

        def m9(foo)
          foo += [bar, baz]
          ^^^ Useless assignment to variable - `foo`. Use `+` instead of `+=`.
        end

        def m10(foo)
          foo += { bar: baz }
          ^^^ Useless assignment to variable - `foo`. Use `+` instead of `+=`.
        end

        def m11(foo)
          foo += (bar + baz)
          ^^^ Useless assignment to variable - `foo`. Use `+` instead of `+=`.
        end

        def m12(foo)
          foo += Bar::Baz
          ^^^ Useless assignment to variable - `foo`. Use `+` instead of `+=`.
        end

        def m13(foo)
          foo += yield
          ^^^ Useless assignment to variable - `foo`. Use `+` instead of `+=`.
        end

        def m14(foo)
          foo += super
          ^^^ Useless assignment to variable - `foo`. Use `+` instead of `+=`.
        end

        def m15(foo)
          foo += /bar/
          ^^^ Useless assignment to variable - `foo`. Use `+` instead of `+=`.
        end
      RUBY

      expect_correction(<<~RUBY)
        def m0(foo)
          foo + bar
        end

        def m2(foo)
          foo + bar(baz)
        end

        def m4(foo)
          foo + bar[baz]
        end

        def m5(foo)
          foo + -bar
        end

        def m6(foo)
          foo + !bar
        end

        def m7(foo)
          foo + bar { baz }
        end

        def m8(foo)
          foo + -> { bar }
        end

        def m9(foo)
          foo + [bar, baz]
        end

        def m10(foo)
          foo + { bar: baz }
        end

        def m11(foo)
          foo + (bar + baz)
        end

        def m12(foo)
          foo + Bar::Baz
        end

        def m13(foo)
          foo + yield
        end

        def m14(foo)
          foo + super
        end

        def m15(foo)
          foo + /bar/
        end
      RUBY
    end
  end

  context 'when a variable is assigned in loop body and unreferenced' do
    it 'registers an offense' do
      expect_offense(<<~RUBY)
        def some_method
          while true
            foo = 1
            ^^^ Useless assignment to variable - `foo`.
          end
        end
      RUBY

      expect_correction(<<~RUBY)
        def some_method
          while true
            1
          end
        end
      RUBY
    end
  end

  context 'when a variable is reassigned at the end of loop body ' \
          'and would be referenced in next iteration' do
    it 'accepts' do
      expect_no_offenses(<<~RUBY)
        def some_method
          total = 0
          foo = 0

          while total < 100
            total += foo
            foo += 1
          end

          total
        end
      RUBY
    end
  end

  context 'when a variable is reassigned at the end of loop body ' \
          'and would be referenced in loop condition' do
    it 'accepts' do
      expect_no_offenses(<<~RUBY)
        def some_method
          total = 0
          foo = 0

          while foo < 100
            total += 1
            foo += 1
          end

          total
        end
      RUBY
    end
  end

  context 'when a setter is invoked with operator assignment in loop body' do
    it 'accepts' do
      expect_no_offenses(<<~RUBY)
        def some_method
          obj = {}

          while obj[:count] < 100
            obj[:count] += 1
          end
        end
      RUBY
    end
  end

  context 'when a variable is reassigned before a block' do
    it 'registers an offense' do
      expect_offense(<<~RUBY)
        def some_method
          foo = 1
          ^^^ Useless assignment to variable - `foo`.
          foo = 2
          bar {
            foo = 3
            puts foo
          }
        end
      RUBY

      expect_correction(<<~RUBY)
        def some_method
          1
          foo = 2
          bar {
            foo = 3
            puts foo
          }
        end
      RUBY
    end

    context 'and the variable is never referenced' do
      it 'registers offenses for all the assignments' do
        expect_offense(<<~RUBY)
          def some_method
            foo = 1
            ^^^ Useless assignment to variable - `foo`.
            foo = 2
            ^^^ Useless assignment to variable - `foo`.
            bar {
              foo = 3
              ^^^ Useless assignment to variable - `foo`.
            }
          end
        RUBY

        expect_correction(<<~RUBY)
          def some_method
            1
            2
            bar {
              3
            }
          end
        RUBY
      end
    end
  end

  context 'when an outer variable is reassigned in a block and never referenced' do
    it 'registers offenses for all the assignments' do
      expect_offense(<<~RUBY)
        prev = nil
        ^^^^ Useless assignment to variable - `prev`.
        [1, 2, 3].each { |item| prev = item }
                                ^^^^ Useless assignment to variable - `prev`.
      RUBY

      expect_correction(<<~RUBY)
        nil
        [1, 2, 3].each { |item| item }
      RUBY
    end

    it 'registers offenses when the variable is reassigned in a lambda' do
      expect_offense(<<~RUBY)
        value = nil
        ^^^^^ Useless assignment to variable - `value`.
        callback = -> { value = 1 }
                        ^^^^^ Useless assignment to variable - `value`.
        callback.call
      RUBY
    end

    it 'registers offenses in a numblock', :ruby27 do
      expect_offense(<<~RUBY)
        prev = nil
        ^^^^ Useless assignment to variable - `prev`.
        [1, 2, 3].each { prev = _1 }
                         ^^^^ Useless assignment to variable - `prev`.
      RUBY
    end

    it 'registers offenses in an itblock', :ruby34 do
      expect_offense(<<~RUBY)
        prev = nil
        ^^^^ Useless assignment to variable - `prev`.
        [1, 2, 3].each { prev = it }
                         ^^^^ Useless assignment to variable - `prev`.
      RUBY
    end
  end

  context 'when an outer variable is reassigned in a block and referenced after it' do
    it 'accepts' do
      expect_no_offenses(<<~RUBY)
        found = false
        items.each { |item| found = true if item.ok? }
        puts found
      RUBY
    end
  end

  context 'when an outer variable is reassigned in a block and referenced in another block' do
    it 'accepts' do
      expect_no_offenses(<<~RUBY)
        value = nil
        writer = -> { value = 1 }
        reader = -> { value }
        writer.call
        reader.call
      RUBY
    end
  end

  context 'when an outer variable is reassigned in a block and read through `binding`' do
    it 'accepts' do
      expect_no_offenses(<<~RUBY)
        value = nil
        foo { value = 1 }
        binding
      RUBY
    end
  end

  context 'when an outer variable is reassigned in a block and its name starts with an underscore' do
    it 'accepts' do
      expect_no_offenses(<<~RUBY)
        _prev = nil
        [1, 2, 3].each { |item| _prev = item }
      RUBY
    end
  end

  context 'when a variable is reassigned in another branch before a block' do
    it 'accepts' do
      expect_no_offenses(<<~RUBY)
        def some_method
          if baz
            foo = 1
          else
            foo = 2
            bar {
              foo = 3
            }
          end

          foo
        end
      RUBY
    end
  end

  context 'when a variable is reassigned in another case branch before a block' do
    it 'accepts' do
      expect_no_offenses(<<~RUBY)
        def some_method
          case baz
          when 1
            foo = 1
          else
            foo = 2
            bar {
              foo = 3
            }
          end

          foo
        end
      RUBY
    end
  end

  context 'when assigning in branch' do
    it 'accepts' do
      expect_no_offenses(<<~RUBY)
        def some_method
          changed = false

          if Random.rand > 1
            changed = true
          end

          [].each do
            changed = true
          end

          puts changed
        end
      RUBY
    end
  end

  context 'when assigning in case' do
    it 'accepts' do
      expect_no_offenses(<<~RUBY)
        def some_method
          changed = false

          case Random.rand
          when 0.5
            changed = true
          when 1..20
            changed = false
          when 21..70
            changed = true
          end

          [].each do
            changed = true
          end

          puts changed
        end
      RUBY
    end
  end

  context "when a variable is reassigned in loop body but won't " \
          'be referenced either next iteration or loop condition' do
    it 'registers an offense' do
      pending 'Requires advanced logic that checks whether the return ' \
              'value of an operator assignment is used or not.'
      expect_offense(<<~RUBY)
        def some_method
          total = 0
          foo = 0

          while total < 100
            total += 1
            foo += 1
            ^^^ Useless assignment to variable - `foo`.
          end

          total
        end
      RUBY

      expect_correction(<<~RUBY)
        def some_method
          total = 0
          foo = 0

          while total < 100
            total += 1
            foo = 1
          end

          total
        end
      RUBY
    end
  end

  context 'when a referenced variable is reassigned ' \
          'but not re-referenced in a method defined in loop' do
    it 'registers an offense' do
      expect_offense(<<~RUBY)
        while true
          def some_method
            foo = 1
            puts foo
            foo = 3
            ^^^ Useless assignment to variable - `foo`.
          end
        end
      RUBY

      expect_correction(<<~RUBY)
        while true
          def some_method
            foo = 1
            puts foo
            3
          end
        end
      RUBY
    end
  end

  context 'when a variable that has same name as outer scope variable ' \
          'is not referenced in a method defined in loop' do
    it 'registers an offense' do
      expect_offense(<<~RUBY)
        foo = 1

        while foo < 100
          foo += 1
          def some_method
            foo = 1
            ^^^ Useless assignment to variable - `foo`.
          end
        end
      RUBY

      expect_correction(<<~RUBY)
        foo = 1

        while foo < 100
          foo += 1
          def some_method
            1
          end
        end
      RUBY
    end
  end

  context 'when a variable is assigned in single branch if and unreferenced' do
    it 'registers an offense' do
      expect_offense(<<~RUBY)
        def some_method(flag)
          if flag
            foo = 1
            ^^^ Useless assignment to variable - `foo`.
          end
        end
      RUBY

      expect_correction(<<~RUBY)
        def some_method(flag)
          if flag
            1
          end
        end
      RUBY
    end
  end

  context 'when an unreferenced variable is reassigned in same branch ' \
          'and referenced after the branching' do
    it 'registers an offense for the unreferenced assignment' do
      expect_offense(<<~RUBY)
        def some_method(flag)
          if flag
            foo = 1
            ^^^ Useless assignment to variable - `foo`.
            foo = 2
          end

          foo
        end
      RUBY

      expect_correction(<<~RUBY)
        def some_method(flag)
          if flag
            1
            foo = 2
          end

          foo
        end
      RUBY
    end
  end

  context 'when a variable is reassigned in single branch if and referenced after the branching' do
    it 'accepts' do
      expect_no_offenses(<<~RUBY)
        def some_method(flag)
          foo = 1

          if flag
            foo = 2
          end

          foo
        end
      RUBY
    end
  end

  context 'when a variable is reassigned in a loop' do
    context 'while loop' do
      it 'accepts' do
        expect_no_offenses(<<~RUBY)
          def while(param)
            ret = 1

            while param != 10
              param += 2
              ret = param + 1
            end

            ret
          end
        RUBY
      end
    end

    context 'post while loop' do
      it 'accepts' do
        expect_no_offenses(<<~RUBY)
          def post_while(param)
            ret = 1

            begin
              param += 2
              ret = param + 1
            end while param < 40

            ret
          end
        RUBY
      end
    end

    context 'until loop' do
      it 'accepts' do
        expect_no_offenses(<<~RUBY)
          def until(param)
            ret = 1

            until param == 10
              param += 2
              ret = param + 1
            end

            ret
          end
        RUBY
      end
    end

    context 'post until loop' do
      it 'accepts' do
        expect_no_offenses(<<~RUBY)
          def post_until(param)
            ret = 1

            begin
              param += 2
              ret = param + 1
            end until param == 10

            ret
          end
        RUBY
      end
    end

    context 'for loop' do
      it 'accepts' do
        expect_no_offenses(<<~RUBY)
          def for(param)
            ret = 1

            for x in param...10
              param += x
              ret = param + 1
            end

            ret
          end
        RUBY
      end
    end
  end

  context 'when a variable is assigned in each branch of if and referenced after the branching' do
    it 'accepts' do
      expect_no_offenses(<<~RUBY)
        def some_method(flag)
          if flag
            foo = 2
          else
            foo = 3
          end

          foo
        end
      RUBY
    end
  end

  context 'when a variable is reassigned in single branch if and referenced in the branch' do
    it 'registers an offense for the unreferenced assignment' do
      expect_offense(<<~RUBY)
        def some_method(flag)
          foo = 1
          ^^^ Useless assignment to variable - `foo`.

          if flag
            foo = 2
            puts foo
          end
        end
      RUBY

      expect_correction(<<~RUBY)
        def some_method(flag)
          1

          if flag
            foo = 2
            puts foo
          end
        end
      RUBY
    end
  end

  context 'when a variable is assigned in each branch of if and referenced in the else branch' do
    it 'registers an offense for the assignment in the if branch' do
      expect_offense(<<~RUBY)
        def some_method(flag)
          if flag
            foo = 2
            ^^^ Useless assignment to variable - `foo`.
          else
            foo = 3
            puts foo
          end
        end
      RUBY

      expect_correction(<<~RUBY)
        def some_method(flag)
          if flag
            2
          else
            foo = 3
            puts foo
          end
        end
      RUBY
    end
  end

  context 'when a variable is reassigned and unreferenced in an if branch ' \
          'while the variable is referenced in the paired else branch' do
    it 'registers an offense for the reassignment in the if branch' do
      expect_offense(<<~RUBY)
        def some_method(flag)
          foo = 1

          if flag
            puts foo
            foo = 2
            ^^^ Useless assignment to variable - `foo`.
          else
            puts foo
          end
        end
      RUBY

      expect_correction(<<~RUBY)
        def some_method(flag)
          foo = 1

          if flag
            puts foo
            2
          else
            puts foo
          end
        end
      RUBY
    end
  end

  context "when there's an unreferenced assignment in top level if branch " \
          'while the variable is referenced in the paired else branch' do
    it 'registers an offense for the assignment in the if branch' do
      expect_offense(<<~RUBY)
        if flag
          foo = 1
          ^^^ Useless assignment to variable - `foo`.
        else
          puts foo
        end
      RUBY

      expect_correction(<<~RUBY)
        if flag
          1
        else
          puts foo
        end
      RUBY
    end
  end

  context "when there's an unreferenced reassignment in an if branch " \
          'while the variable is referenced in the paired elsif branch' do
    it 'registers an offense for the reassignment in the if branch' do
      expect_offense(<<~RUBY)
        def some_method(flag_a, flag_b)
          foo = 1

          if flag_a
            puts foo
            foo = 2
            ^^^ Useless assignment to variable - `foo`.
          elsif flag_b
            puts foo
          end
        end
      RUBY

      expect_correction(<<~RUBY)
        def some_method(flag_a, flag_b)
          foo = 1

          if flag_a
            puts foo
            2
          elsif flag_b
            puts foo
          end
        end
      RUBY
    end
  end

  context "when there's an unreferenced reassignment in an if branch " \
          'while the variable is referenced in a case branch ' \
          'in the paired else branch' do
    it 'registers an offense for the reassignment in the if branch' do
      expect_offense(<<~RUBY)
        def some_method(flag_a, flag_b)
          foo = 1

          if flag_a
            puts foo
            foo = 2
            ^^^ Useless assignment to variable - `foo`.
          else
            case
            when flag_b
              puts foo
            end
          end
        end
      RUBY

      expect_correction(<<~RUBY)
        def some_method(flag_a, flag_b)
          foo = 1

          if flag_a
            puts foo
            2
          else
            case
            when flag_b
              puts foo
            end
          end
        end
      RUBY
    end
  end

  context 'when an assignment in an if branch is referenced in another if branch' do
    it 'accepts' do
      expect_no_offenses(<<~RUBY)
        def some_method(flag_a, flag_b)
          if flag_a
            foo = 1
          end

          if flag_b
            puts foo
          end
        end
      RUBY
    end
  end

  context 'when a variable is assigned in branch of modifier if ' \
          'that references the variable in its conditional clause' \
          'and referenced after the branching' do
    it 'accepts' do
      expect_no_offenses(<<~RUBY)
        def some_method(flag)
          foo = 1 unless foo
          puts foo
        end
      RUBY
    end
  end

  context 'when a variable is assigned in branch of modifier if ' \
          'that references the variable in its conditional clause' \
          'and unreferenced' do
    it 'registers an offense' do
      expect_offense(<<~RUBY)
        def some_method(flag)
          foo = 1 unless foo
          ^^^ Useless assignment to variable - `foo`.
        end
      RUBY

      expect_correction(<<~RUBY)
        def some_method(flag)
          1 unless foo
        end
      RUBY
    end
  end

  context 'when a variable is assigned on each side of && and referenced after the &&' do
    it 'accepts' do
      expect_no_offenses(<<~RUBY)
        def some_method
          (foo = do_something_returns_object_or_nil) && (foo = 1)
          foo
        end
      RUBY
    end
  end

  context 'when an unreferenced variable is reassigned ' \
          'on the left side of && and referenced after the &&' do
    it 'registers an offense for the unreferenced assignment' do
      expect_offense(<<~RUBY)
        def some_method
          foo = 1
          ^^^ Useless assignment to variable - `foo`.
          (foo = do_something_returns_object_or_nil) && do_something
          foo
        end
      RUBY

      expect_correction(<<~RUBY)
        def some_method
          1
          (foo = do_something_returns_object_or_nil) && do_something
          foo
        end
      RUBY
    end
  end

  context 'when an unreferenced variable is reassigned ' \
          'on the right side of && and referenced after the &&' do
    it 'accepts' do
      expect_no_offenses(<<~RUBY)
        def some_method
          foo = 1
          do_something_returns_object_or_nil && foo = 2
          foo
        end
      RUBY
    end
  end

  context 'when an unreferenced variable is reassigned ' \
          'on the right side of &&= and referenced after the &&=' do
    it 'accepts' do
      expect_no_offenses(<<~RUBY)
        def some_method(bar)
          foo = 1
          bar &&= (foo = 2)
          [foo, bar]
        end
      RUBY
    end
  end

  context 'when an unreferenced variable is reassigned ' \
          'on the right side of ||= and referenced after the ||=' do
    it 'accepts' do
      expect_no_offenses(<<~RUBY)
        def some_method(bar)
          foo = 1
          bar ||= (foo = 2)
          [foo, bar]
        end
      RUBY
    end
  end

  context 'when an unreferenced variable is reassigned ' \
          'on the right side of += and referenced after the +=' do
    it 'accepts' do
      expect_no_offenses(<<~RUBY)
        def some_method(bar)
          foo = 1
          bar += (foo = 2)
          [foo, bar]
        end
      RUBY
    end
  end

  context 'when a variable is reassigned while referencing itself in rhs and referenced' do
    it 'accepts' do
      expect_no_offenses(<<~RUBY)
        def some_method
          foo = [1, 2]
          foo = foo.map { |i| i + 1 }
          puts foo
        end
      RUBY
    end

    it 'registers an offense when the reassignment is the last statement' do
      expect_offense(<<~RUBY)
        foo = [1, 2]
        foo = foo.map { |i| i + 1 }
        ^^^ Useless assignment to variable - `foo`.
      RUBY

      expect_correction(<<~RUBY)
        foo = [1, 2]
        foo.map { |i| i + 1 }
      RUBY
    end
  end

  context 'when a variable is reassigned with binary operator assignment and referenced' do
    it 'accepts' do
      expect_no_offenses(<<~RUBY)
        def some_method
          foo = 1
          foo += 1
          foo
        end
      RUBY
    end
  end

  context 'when a variable is reassigned with logical operator assignment and referenced' do
    it 'accepts' do
      expect_no_offenses(<<~RUBY)
        def some_method
          foo = do_something_returns_object_or_nil
          foo ||= 1
          foo
        end
      RUBY
    end
  end

  context 'when a variable is reassigned with binary operator ' \
          'assignment while assigning to itself in rhs ' \
          'then referenced' do
    it 'registers an offense for the assignment in rhs' do
      expect_offense(<<~RUBY)
        def some_method
          foo = 1
          foo += foo = 2
                 ^^^ Useless assignment to variable - `foo`.
          foo
        end
      RUBY

      expect_correction(<<~RUBY)
        def some_method
          foo = 1
          foo += 2
          foo
        end
      RUBY
    end
  end

  context 'when a variable is assigned first with ||= and referenced' do
    it 'accepts' do
      expect_no_offenses(<<~RUBY)
        def some_method
          foo ||= 1
          foo
        end
      RUBY
    end
  end

  context 'when a variable is assigned with ||= at the last expression of the scope' do
    it 'registers an offense' do
      expect_offense(<<~RUBY)
        def some_method
          foo = do_something_returns_object_or_nil
          foo ||= 1
          ^^^ Useless assignment to variable - `foo`. Use `||` instead of `||=`.
        end
      RUBY

      expect_no_corrections
    end
  end

  context 'when a variable is assigned with ||= before the last expression of the scope' do
    it 'registers an offense' do
      expect_offense(<<~RUBY)
        def some_method
          foo = do_something_returns_object_or_nil
          foo ||= 1
          ^^^ Useless assignment to variable - `foo`.
          some_return_value
        end
      RUBY

      expect_no_corrections
    end
  end

  context 'when a variable is assigned with multiple assignment and unreferenced' do
    it 'registers an offense' do
      expect_offense(<<~RUBY)
        def some_method
          foo, bar = do_something
               ^^^ Useless assignment to variable - `bar`. Use `_` or `_bar` as a variable name to indicate that it won't be used.
          puts foo
        end
      RUBY

      expect_correction(<<~RUBY)
        def some_method
          foo, _ = do_something
          puts foo
        end
      RUBY
    end
  end

  context 'when a variable is assigned as an argument to a method given to multiple assignment' do
    it 'registers an offense' do
      expect_offense(<<~RUBY)
        def some_method
          a, b = func(c = 3)
                      ^ Useless assignment to variable - `c`.
          [a, b]
        end
      RUBY

      expect_correction(<<~RUBY)
        def some_method
          a, b = func(3)
          [a, b]
        end
      RUBY
    end
  end

  context 'when a variable is assigned as an argument to a method given to multiple assignment and later used' do
    it 'does not register an offense' do
      expect_no_offenses(<<~RUBY)
        def some_method
          a, b = func(c = 3)
          [a, b, c]
        end
      RUBY
    end
  end

  context 'when variables are assigned using chained assignment and remain unreferenced' do
    it 'registers an offense' do
      expect_offense(<<~RUBY)
        def some_method
          foo = bar = do_something
          ^^^ Useless assignment to variable - `foo`.
        end
      RUBY

      expect_correction(<<~RUBY)
        def some_method
          bar = do_something
        end
      RUBY
    end
  end

  context 'when same name variables are assigned using chained assignment' do
    it 'registers an offense' do
      expect_offense(<<~RUBY)
        def some_method
          foo = foo = do_something
          ^^^ Useless assignment to variable - `foo`.
        end
      RUBY

      expect_correction(<<~RUBY)
        def some_method
          foo = do_something
        end
      RUBY
    end
  end

  context 'when variables are assigned using unary operator in chained assignment and remain unreferenced' do
    it 'registers an offense' do
      expect_offense(<<~RUBY)
        def some_method
          foo = -bar = do_something
          ^^^ Useless assignment to variable - `foo`.
        end
      RUBY

      expect_correction(<<~RUBY)
        def some_method
          -bar = do_something
        end
      RUBY
    end
  end

  context 'when variables are assigned with sequential assignment using the comma operator and unreferenced' do
    it 'registers an offense' do
      expect_offense(<<~RUBY)
        def some_method
          foo = 1, bar = 2
          ^^^ Useless assignment to variable - `foo`.
                   ^^^ Useless assignment to variable - `bar`.
        end
      RUBY

      # NOTE: Removing the unused variables causes a syntax error, so it can't be autocorrected.
      expect_no_corrections
    end
  end

  context 'when a variable is reassigned with multiple assignment ' \
          'while referencing itself in rhs and referenced' do
    it 'accepts' do
      expect_no_offenses(<<~RUBY)
        def some_method
          foo = 1
          foo, bar = do_something(foo)
          puts foo, bar
        end
      RUBY
    end
  end

  context 'when part of a multiple assignment is enclosed in parentheses' do
    it 'registers an offense when the variable in parentheses is not used' do
      expect_offense(<<~RUBY)
        def some_method
          foo, (bar, baz) = do_something
                     ^^^ Useless assignment to variable - `baz`. Use `_` or `_baz` as a variable name to indicate that it won't be used.
          puts foo, bar
        end
      RUBY

      expect_correction(<<~RUBY)
        def some_method
          foo, (bar, _) = do_something
          puts foo, bar
        end
      RUBY
    end

    it 'registers an offense when the variable in nested parentheses is not used' do
      expect_offense(<<~RUBY)
        def some_method
          foo, (bar, (baz, qux)) = do_something
                           ^^^ Useless assignment to variable - `qux`. Use `_` or `_qux` as a variable name to indicate that it won't be used.
          puts foo, bar, baz
        end
      RUBY

      expect_correction(<<~RUBY)
        def some_method
          foo, (bar, (baz, _)) = do_something
          puts foo, bar, baz
        end
      RUBY
    end
  end

  context 'when part of a multiple assignment is enclosed in parentheses with splat' do
    it 'registers an offense when the variable is not used' do
      expect_offense(<<~RUBY)
        def some_method
          (foo, bar), *baz = do_something
                       ^^^ Useless assignment to variable - `baz`. Use `_` or `_baz` as a variable name to indicate that it won't be used.
          puts foo, bar
        end
      RUBY

      expect_correction(<<~RUBY)
        def some_method
          (foo, bar), *_ = do_something
          puts foo, bar
        end
      RUBY
    end

    it 'registers an offense when the variable is not used in nested assignment' do
      expect_offense(<<~RUBY)
        def some_method
          foo, (*bar, baz) = do_something
                 ^^^ Useless assignment to variable - `bar`. Use `_` or `_bar` as a variable name to indicate that it won't be used.
          puts foo, baz
        end
      RUBY

      expect_correction(<<~RUBY)
        def some_method
          foo, (*_, baz) = do_something
          puts foo, baz
        end
      RUBY
    end
  end

  context 'when a variable is assigned with rest assignment and unreferenced' do
    it 'registers an offense' do
      expect_offense(<<~RUBY)
        def some_method
          foo, *bar = do_something
                ^^^ Useless assignment to variable - `bar`. Use `_` or `_bar` as a variable name to indicate that it won't be used.
          puts foo
        end
      RUBY

      expect_correction(<<~RUBY)
        def some_method
          foo, *_ = do_something
          puts foo
        end
      RUBY
    end
  end

  context 'when a variable is assigned in loop body and referenced in post while condition' do
    it 'accepts' do
      expect_no_offenses(<<~RUBY)
        begin
          a = (a || 0) + 1
          puts a
        end while a <= 2
      RUBY
    end
  end

  context 'when a variable is assigned in loop body and referenced in post until condition' do
    it 'accepts' do
      expect_no_offenses(<<~RUBY)
        begin
          a = (a || 0) + 1
          puts a
        end until a > 2
      RUBY
    end
  end

  context 'when a variable is assigned in main body of begin with rescue but unreferenced' do
    it 'registers an offense' do
      expect_offense(<<~RUBY)
        begin
          do_something
          foo = true
          ^^^ Useless assignment to variable - `foo`.
        rescue
          do_anything
        end
      RUBY

      expect_correction(<<~RUBY)
        begin
          do_something
          true
        rescue
          do_anything
        end
      RUBY
    end
  end

  context 'when a variable is assigned in main body of begin, rescue ' \
          'and else then referenced after the begin' do
    it 'accepts' do
      expect_no_offenses(<<~RUBY)
        begin
          do_something
          foo = :in_begin
        rescue FirstError
          foo = :in_first_rescue
        rescue SecondError
          foo = :in_second_rescue
        else
          foo = :in_else
        end

        puts foo
      RUBY
    end
  end

  context 'when a variable is reassigned multiple times ' \
          'in main body of begin then referenced after the begin' do
    it 'accepts' do
      expect_no_offenses(<<~RUBY)
        begin
          status = :initial
          connect_sometimes_fails!
          status = :connected
          fetch_sometimes_fails!
          status = :fetched
        rescue
          do_something
        end

        puts status
      RUBY
    end
  end

  context 'when a variable is reassigned multiple times ' \
          'in main body of begin then referenced in rescue' do
    it 'accepts' do
      expect_no_offenses(<<~RUBY)
        begin
          status = :initial
          connect_sometimes_fails!
          status = :connected
          fetch_sometimes_fails!
          status = :fetched
        rescue
          puts status
        end
      RUBY
    end
  end

  context 'when a variable is reassigned multiple times ' \
          'in main body of begin then referenced in ensure' do
    it 'accepts' do
      expect_no_offenses(<<~RUBY)
        begin
          status = :initial
          connect_sometimes_fails!
          status = :connected
          fetch_sometimes_fails!
          status = :fetched
        ensure
          puts status
        end
      RUBY
    end
  end

  context 'when a variable is reassigned multiple times in a conditional ' \
          'in main body of begin then referenced in rescue' do
    it 'accepts' do
      expect_no_offenses(<<~RUBY)
        def some_method(items)
          step = :load
          begin
            unless items.empty?
              step = :prepare
              prepare(items)
              step = :process
              process(items)
            end
          rescue StandardError => e
            puts "failed during \#{step}: \#{e.message}"
          end
        end
      RUBY
    end
  end

  context 'when a variable is reassigned multiple times in a nested conditional ' \
          'in main body of begin then referenced in rescue' do
    it 'accepts' do
      expect_no_offenses(<<~RUBY)
        def some_method(items, flag)
          step = :load
          begin
            unless items.empty?
              if flag
                step = :prepare
                prepare(items)
                step = :process
                process(items)
              end
            end
          rescue StandardError
            puts step
          end
        end
      RUBY
    end
  end

  context 'when a variable is reassigned multiple times in a conditional ' \
          'in main body of begin with ensure then referenced in an outer rescue' do
    it 'accepts' do
      expect_no_offenses(<<~RUBY)
        def some_method(flag)
          status = :initial
          begin
            begin
              if flag
                status = :connected
                fetch_sometimes_fails!
                status = :fetched
              end
            ensure
              cleanup
            end
          rescue StandardError
            puts status
          end
        end
      RUBY
    end
  end

  context 'when a variable is reassigned multiple times in a conditional ' \
          'in main body of begin then referenced after the begin' do
    it 'accepts' do
      expect_no_offenses(<<~RUBY)
        def some_method(flag)
          status = :initial
          begin
            if flag
              status = :connected
              fetch_sometimes_fails!
              status = :fetched
            end
          rescue StandardError
            do_something
          end

          puts status
        end
      RUBY
    end
  end

  context 'when a variable is reassigned multiple times in a conditional ' \
          'in main body of begin then referenced in ensure' do
    it 'accepts' do
      expect_no_offenses(<<~RUBY)
        def some_method(flag)
          status = :initial
          begin
            if flag
              status = :connected
              fetch_sometimes_fails!
              status = :fetched
            end
          ensure
            puts status
          end
        end
      RUBY
    end
  end

  context 'when a variable is reassigned multiple times in a conditional ' \
          'in main body of begin then referenced later in the main body' do
    it 'registers an offense' do
      expect_offense(<<~RUBY)
        def some_method(flag)
          begin
            if flag
              status = :connected
              ^^^^^^ Useless assignment to variable - `status`.
              fetch_sometimes_fails!
              status = :fetched
            end
            puts status
          rescue StandardError
            do_something
          end
        end
      RUBY

      expect_correction(<<~RUBY)
        def some_method(flag)
          begin
            if flag
              :connected
              fetch_sometimes_fails!
              status = :fetched
            end
            puts status
          rescue StandardError
            do_something
          end
        end
      RUBY
    end
  end

  context 'when a variable is reassigned multiple times in a conditional in a block ' \
          'and the block is in main body of begin in the outer scope' do
    it 'registers an offense' do
      expect_offense(<<~RUBY)
        def some_method(items, flag)
          begin
            items.each do
              status = :initial
              if flag
                status = :connected
                ^^^^^^ Useless assignment to variable - `status`.
                fetch_sometimes_fails!
                status = :fetched
              end
              puts status
            end
          rescue StandardError
            do_something
          end
        end
      RUBY

      expect_correction(<<~RUBY)
        def some_method(items, flag)
          begin
            items.each do
              status = :initial
              if flag
                :connected
                fetch_sometimes_fails!
                status = :fetched
              end
              puts status
            end
          rescue StandardError
            do_something
          end
        end
      RUBY
    end
  end

  context 'when a variable is reassigned multiple times in rescue and referenced after the begin' do
    it 'registers an offense' do
      expect_offense(<<~RUBY)
        foo = false

        begin
          do_something
        rescue
          foo = true
          ^^^ Useless assignment to variable - `foo`.
          foo = true
        end

        puts foo
      RUBY

      expect_correction(<<~RUBY)
        foo = false

        begin
          do_something
        rescue
          true
          foo = true
        end

        puts foo
      RUBY
    end
  end

  context 'when a variable is reassigned multiple times ' \
          'in rescue with ensure then referenced after the begin' do
    it 'registers an offense' do
      expect_offense(<<~RUBY)
        foo = false

        begin
          do_something
        rescue
          foo = true
          ^^^ Useless assignment to variable - `foo`.
          foo = true
        ensure
          do_anything
        end

        puts foo
      RUBY

      expect_correction(<<~RUBY)
        foo = false

        begin
          do_something
        rescue
          true
          foo = true
        ensure
          do_anything
        end

        puts foo
      RUBY
    end
  end

  context 'when a variable is reassigned multiple times ' \
          'in ensure with rescue then referenced after the begin' do
    it 'registers an offense' do
      expect_offense(<<~RUBY)
        begin
          do_something
        rescue
          do_anything
        ensure
          foo = true
          ^^^ Useless assignment to variable - `foo`.
          foo = true
        end

        puts foo
      RUBY

      expect_correction(<<~RUBY)
        begin
          do_something
        rescue
          do_anything
        ensure
          true
          foo = true
        end

        puts foo
      RUBY
    end
  end

  context 'when a variable is assigned at the end of rescue and would be referenced with retry' do
    it 'accepts' do
      expect_no_offenses(<<~RUBY)
        retried = false

        begin
          do_something
        rescue
          fail if retried
          retried = true
          retry
        end
      RUBY
    end
  end

  context 'when a variable is assigned with operator assignment ' \
          'in rescue and would be referenced with retry' do
    it 'accepts' do
      expect_no_offenses(<<~RUBY)
        retry_count = 0

        begin
          do_something
        rescue
          fail if (retry_count += 1) > 3
          retry
        end
      RUBY
    end
  end

  context 'when a variable is assigned ' \
          'in main body of begin, rescue and else ' \
          'and reassigned in ensure then referenced after the begin' do
    it 'registers offenses for each assignment before ensure' do
      expect_offense(<<~RUBY)
        begin
          do_something
          foo = :in_begin
          ^^^ Useless assignment to variable - `foo`.
        rescue FirstError
          foo = :in_first_rescue
          ^^^ Useless assignment to variable - `foo`.
        rescue SecondError
          foo = :in_second_rescue
          ^^^ Useless assignment to variable - `foo`.
        else
          foo = :in_else
          ^^^ Useless assignment to variable - `foo`.
        ensure
          foo = :in_ensure
        end

        puts foo
      RUBY

      expect_correction(<<~RUBY)
        begin
          do_something
          :in_begin
        rescue FirstError
          :in_first_rescue
        rescue SecondError
          :in_second_rescue
        else
          :in_else
        ensure
          foo = :in_ensure
        end

        puts foo
      RUBY
    end
  end

  context 'when a rescued error variable is wrongly tried to be referenced ' \
          'in another rescue body' do
    it 'registers an offense' do
      expect_offense(<<~RUBY)
        begin
          do_something
        rescue FirstError => error
                             ^^^^^ Useless assignment to variable - `error`.
        rescue SecondError
          p error # => nil
        end
      RUBY

      expect_correction(<<~RUBY)
        begin
          do_something
        rescue FirstError
        rescue SecondError
          p error # => nil
        end
      RUBY
    end
  end

  context 'when a rescued error variable is not used and no exception type is specified' do
    it 'registers an offense' do
      expect_offense(<<~RUBY)
        begin
          do_something
        rescue => error
                  ^^^^^ Useless assignment to variable - `error`.
        end
      RUBY

      expect_correction(<<~RUBY)
        begin
          do_something
        rescue
        end
      RUBY
    end
  end

  context 'when a method argument is reassigned and zero arity super is called' do
    it 'accepts' do
      expect_no_offenses(<<~RUBY)
        def some_method(foo)
          foo = 1
          super
        end
      RUBY
    end
  end

  context 'when a local variable is unreferenced and zero arity super is called' do
    it 'registers an offense' do
      expect_offense(<<~RUBY)
        def some_method(bar)
          foo = 1
          ^^^ Useless assignment to variable - `foo`.
          super
        end
      RUBY

      expect_correction(<<~RUBY)
        def some_method(bar)
          1
          super
        end
      RUBY
    end
  end

  context 'when a method argument is reassigned but not passed to super' do
    it 'registers an offense' do
      expect_offense(<<~RUBY)
        def some_method(foo, bar)
          foo = 1
          ^^^ Useless assignment to variable - `foo`.
          super(bar)
        end
      RUBY

      expect_correction(<<~RUBY)
        def some_method(foo, bar)
          1
          super(bar)
        end
      RUBY
    end
  end

  context 'when a named capture is unreferenced in top level' do
    it 'registers an offense' do
      expect_offense(<<~RUBY)
        /(?<foo>\w+)/ =~ 'FOO'
        ^^^^^^^^^^^^ Useless assignment to variable - `foo`.
      RUBY

      expect_correction(<<~RUBY)
        /(?:\w+)/ =~ 'FOO'
      RUBY
    end
  end

  context 'when a named capture written with quotes is unreferenced' do
    it 'registers an offense' do
      expect_offense(<<~'RUBY')
        /(?'foo'\w+)/ =~ 'FOO'
        ^^^^^^^^^^^^^ Useless assignment to variable - `foo`.
      RUBY

      expect_correction(<<~'RUBY')
        /(?:\w+)/ =~ 'FOO'
      RUBY
    end
  end

  context 'when a named capture is unreferenced in other than top level' do
    it 'registers an offense' do
      expect_offense(<<~'RUBY')
        def some_method
          /(?<foo>\w+)/ =~ 'FOO'
          ^^^^^^^^^^^^^ Useless assignment to variable - `foo`.
        end
      RUBY

      expect_correction(<<~'RUBY')
        def some_method
          /(?:\w+)/ =~ 'FOO'
        end
      RUBY
    end
  end

  context 'when an unreferenced named capture is referenced in the regexp' do
    it 'registers an offense but does not correct for a backreference' do
      expect_offense(<<~'RUBY')
        def some_method(str)
          if /(?<quote>['"])(?<value>.*?)\k<quote>/ =~ str
             ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Useless assignment to variable - `quote`.
            value
          end
        end
      RUBY

      expect_no_corrections
    end

    it 'registers an offense but does not correct for a subexpression call' do
      expect_offense(<<~'RUBY')
        /(?<foo>\w+) \g'foo'/ =~ 'FOO BAR'
        ^^^^^^^^^^^^^^^^^^^^^ Useless assignment to variable - `foo`.
      RUBY

      expect_no_corrections
    end

    ['(?(<quote>)")', %q{(?('quote')")}].each do |conditional|
      it "registers an offense but does not correct for the conditional group `#{conditional}`" do
        expect_offense(<<~RUBY, conditional: conditional)
          /(?<quote>")?foo%{conditional}/ =~ str
          ^^^^^^^^^^^^^^^^^{conditional}^ Useless assignment to variable - `quote`.
        RUBY

        expect_no_corrections
      end
    end
  end

  context 'when an unreferenced named capture is referenced through the match data' do
    [
      '$~[:year]', "$~['year']", '$~', '$1', 'Regexp.last_match(:year)', 'Regexp.last_match(1)',
      '::Regexp.last_match[:year]', '$LAST_MATCH_INFO[:year]', '$+', '$LAST_PAREN_MATCH',
      "$1['20']", "$+['20']", "$LAST_PAREN_MATCH['20']", "Regexp.last_match(1)['20']"
    ].each do |reference|
      it "registers an offense but does not correct for `#{reference}`" do
        expect_offense(<<~'RUBY', reference: reference)
          def some_method(str)
            return unless /(?<year>\d+)/ =~ str
                          ^^^^^^^^^^^^^^ Useless assignment to variable - `year`.

            items.map { %{reference} }
          end
        RUBY

        expect_no_corrections
      end
    end

    it 'registers an offense and corrects when only another capture is referenced' do
      expect_offense(<<~'RUBY')
        def some_method(str)
          /(?<Year>\d+)-(?<month>\d+)/ =~ str
          ^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Useless assignment to variable - `month`.
          Regexp.last_match('Year')
        end
      RUBY

      expect_correction(<<~'RUBY')
        def some_method(str)
          /(?<Year>\d+)-(?:\d+)/ =~ str
          Regexp.last_match('Year')
        end
      RUBY
    end

    it 'registers an offense and corrects when the match data is referenced in another method' do
      expect_offense(<<~'RUBY')
        def some_method(str)
          /(?<year>\d+)/ =~ str
          ^^^^^^^^^^^^^^ Useless assignment to variable - `year`.
        end

        def another_method(str)
          $1 if /(\d+)/ =~ str
        end
      RUBY

      expect_correction(<<~'RUBY')
        def some_method(str)
          /(?:\d+)/ =~ str
        end

        def another_method(str)
          $1 if /(\d+)/ =~ str
        end
      RUBY
    end
  end

  context 'when a named capture is referenced' do
    it 'accepts' do
      expect_no_offenses(<<~RUBY)
        def some_method
          /(?<foo>\w+)(?<bar>\s+)/ =~ 'FOO'
          puts foo
          puts bar
        end
      RUBY
    end
  end

  context 'when a named capture is not a valid local variable name' do
    it 'accepts a name starting with an uppercase letter' do
      expect_no_offenses(<<~'RUBY')
        def some_method(str)
          /(?<Indent> *)\w+\n\g<Indent>\w+/ =~ str
        end
      RUBY
    end

    it 'accepts a name starting with a non-ASCII uppercase letter' do
      expect_no_offenses(<<~'RUBY')
        def some_method(str)
          /(?<Été>\d+)/ =~ str
        end
      RUBY
    end

    it 'accepts a name that is a reserved word' do
      expect_no_offenses(<<~'RUBY')
        def some_method(str)
          /(?<class>\w+)/ =~ str
        end
      RUBY
    end

    it 'registers an offense only for an unreferenced capture that is a local variable' do
      expect_offense(<<~'RUBY')
        def some_method(str)
          /(?<Year>\d+)-(?<month>\d+)/ =~ str
          ^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Useless assignment to variable - `month`.
          $~[:Year]
        end
      RUBY

      expect_correction(<<~'RUBY')
        def some_method(str)
          /(?<Year>\d+)-(?:\d+)/ =~ str
          $~[:Year]
        end
      RUBY
    end
  end

  context 'when a named capture with a non-ASCII name is referenced' do
    it 'accepts' do
      expect_no_offenses(<<~'RUBY')
        def some_method(str)
          /(?<année>\d+)/ =~ str
          année
        end
      RUBY
    end
  end

  context 'when a named capture with a non-ASCII name is unreferenced' do
    it 'registers an offense' do
      expect_offense(<<~'RUBY')
        def some_method(str)
          /(?<année>\d+)/ =~ str
          ^^^^^^^^^^^^^^^ Useless assignment to variable - `année`.
        end
      RUBY

      expect_correction(<<~'RUBY')
        def some_method(str)
          /(?:\d+)/ =~ str
        end
      RUBY
    end
  end

  context 'when a variable is referenced in rhs of named capture expression' do
    it 'accepts' do
      expect_no_offenses(<<~RUBY)
        def some_method
          foo = 'some string'
          /(?<foo>\w+)/ =~ foo
          puts foo
        end
      RUBY
    end
  end

  context 'when a pattern match variable is assigned with `in` and referenced in a block', :ruby27 do
    it 'does not register an offense' do
      expect_no_offenses(<<~RUBY)
        def some_method
          foo in { bar: bar }
          baz { bar -= 1 }
          foo
        end
      RUBY
    end
  end

  context 'when a pattern match variable is assigned with `in` and unreferenced in a block', :ruby27 do
    it 'registers an offense' do
      expect_offense(<<~RUBY)
        def some_method
          foo in { bar: bar }
          baz { qux -= 1 }
                ^^^ Useless assignment to variable - `qux`. Use `-` instead of `-=`.
          foo
        end
      RUBY

      expect_correction(<<~RUBY)
        def some_method
          foo in { bar: bar }
          baz { qux - 1 }
          foo
        end
      RUBY
    end
  end

  context 'when a pattern match variable is assigned with `=>` and referenced in a block', :ruby30 do
    it 'does not register an offense' do
      expect_no_offenses(<<~RUBY)
        def some_method
          foo => { bar: bar }
          baz { bar -= 1 }
          foo
        end
      RUBY
    end
  end

  context 'when a pattern match variable is assigned with `=>` and unreferenced in a block', :ruby30 do
    it 'registers an offense' do
      expect_offense(<<~RUBY)
        def some_method
          foo => { bar: bar }
          baz { qux -= 1 }
                ^^^ Useless assignment to variable - `qux`. Use `-` instead of `-=`.
          foo
        end
      RUBY

      expect_correction(<<~RUBY)
        def some_method
          foo => { bar: bar }
          baz { qux - 1 }
          foo
        end
      RUBY
    end
  end

  context 'when a variable is assigned in begin and referenced outside' do
    it 'accepts' do
      expect_no_offenses(<<~RUBY)
        def some_method
          begin
            foo = 1
          end
          puts foo
        end
      RUBY
    end
  end

  context 'when a variable is shadowed by a block argument and unreferenced' do
    it 'registers an offense' do
      expect_offense(<<~RUBY)
        def some_method
          foo = 1
          ^^^ Useless assignment to variable - `foo`.
          1.times do |foo|
            puts foo
          end
        end
      RUBY

      expect_correction(<<~RUBY)
        def some_method
          1
          1.times do |foo|
            puts foo
          end
        end
      RUBY
    end
  end

  context 'when a variable is not used and the name starts with _' do
    it 'accepts' do
      expect_no_offenses(<<~RUBY)
        def some_method
          _foo = 1
          bar = 2
          puts bar
        end
      RUBY
    end
  end

  context 'when a method argument is not used' do
    it 'accepts' do
      expect_no_offenses(<<~RUBY)
        def some_method(arg)
        end
      RUBY
    end
  end

  context 'when an optional method argument is not used' do
    it 'accepts' do
      expect_no_offenses(<<~RUBY)
        def some_method(arg = nil)
        end
      RUBY
    end
  end

  context 'when a block method argument is not used' do
    it 'accepts' do
      expect_no_offenses(<<~RUBY)
        def some_method(&block)
        end
      RUBY
    end
  end

  context 'when a splat method argument is not used' do
    it 'accepts' do
      expect_no_offenses(<<~RUBY)
        def some_method(*args)
        end
      RUBY
    end
  end

  context 'when an optional keyword method argument is not used' do
    it 'accepts' do
      expect_no_offenses(<<~RUBY)
        def some_method(name: value)
        end
      RUBY
    end
  end

  context 'when a keyword splat method argument is used' do
    it 'accepts' do
      expect_no_offenses(<<~RUBY)
        def some_method(name: value, **rest_keywords)
          p rest_keywords
        end
      RUBY
    end
  end

  context 'when a keyword splat method argument is not used' do
    it 'accepts' do
      expect_no_offenses(<<~RUBY)
        def some_method(name: value, **rest_keywords)
        end
      RUBY
    end
  end

  context 'when an anonymous keyword splat method argument is defined' do
    it 'accepts' do
      expect_no_offenses(<<~RUBY)
        def some_method(name: value, **)
        end
      RUBY
    end
  end

  context 'when a block argument is not used' do
    it 'accepts' do
      expect_no_offenses(<<~RUBY)
        1.times do |i|
        end
      RUBY
    end
  end

  context 'when there is only one AST node and it is unused variable' do
    it 'registers an offense' do
      expect_offense(<<~RUBY)
        foo = 1
        ^^^ Useless assignment to variable - `foo`.
      RUBY

      expect_correction(<<~RUBY)
        1
      RUBY
    end
  end

  context 'when a variable is assigned while being passed to a method taking block' do
    context 'and the variable is used' do
      it 'accepts' do
        expect_no_offenses(<<~RUBY)
          some_method(foo = 1) do
          end
          puts foo
        RUBY
      end
    end

    context 'and the variable is not used' do
      it 'registers an offense' do
        expect_offense(<<~RUBY)
          some_method(foo = 1) do
                      ^^^ Useless assignment to variable - `foo`.
          end
        RUBY

        expect_correction(<<~RUBY)
          some_method(1) do
          end
        RUBY
      end
    end
  end

  context 'when a variable is assigned and passed to a method followed by method taking block' do
    it 'accepts' do
      expect_no_offenses(<<~RUBY)
        pattern = '*.rb'
        Dir.glob(pattern).map do |path|
        end
      RUBY
    end
  end

  context 'when a useless assignment wraps a block containing another useless assignment' do
    it 'registers offenses and corrects' do
      expect_offense(<<~RUBY)
        foo = do_something {
        ^^^ Useless assignment to variable - `foo`.
          bar = do_something_else
          ^^^ Useless assignment to variable - `bar`.
        }
      RUBY

      expect_correction(<<~RUBY)
        do_something {
          do_something_else
        }
      RUBY
    end
  end

  context 'using numbered block parameter', :ruby27 do
    it 'does not register an offense when the variable is used' do
      expect_no_offenses(<<~RUBY)
        var = 42

        do_something { _1 == var }
      RUBY
    end

    it 'does not register an offense when the variable is assigned and later used' do
      expect_no_offenses(<<~RUBY)
        var = nil

        do_something { var = _1 }

        something_else(var)
      RUBY
    end
  end

  context 'using `it` block parameter', :ruby34 do
    it 'does not register an offense when the variable is used' do
      expect_no_offenses(<<~RUBY)
        var = 42

        do_something { it == var }
      RUBY
    end

    it 'does not register an offense when the variable is assigned and later used' do
      expect_no_offenses(<<~RUBY)
        var = nil

        do_something { var = it }

        something_else(var)
      RUBY
    end
  end

  # regression test, from problem in Locatable
  context 'when a variable is assigned in 2 identical if branches' do
    it "doesn't think 1 of the 2 assignments is useless" do
      expect_no_offenses(<<~RUBY)
        def foo
          if bar
            foo = 1
          else
            foo = 1
          end
          foo.bar.baz
        end
      RUBY
    end
  end

  describe 'similar name suggestion' do
    context "when there's a similar variable-like method invocation" do
      it 'suggests the method name' do
        expect_offense(<<~RUBY)
          def some_method
            enviromnent = {}
            ^^^^^^^^^^^ Useless assignment to variable - `enviromnent`. Did you mean `environment`?
            another_symbol
            puts environment
          end
        RUBY

        expect_correction(<<~RUBY)
          def some_method
            {}
            another_symbol
            puts environment
          end
        RUBY
      end
    end

    context "when there's a similar variable" do
      it 'suggests the variable name' do
        expect_offense(<<~RUBY)
          def some_method
            environment = nil
            another_symbol
            enviromnent = {}
            ^^^^^^^^^^^ Useless assignment to variable - `enviromnent`. Did you mean `environment`?
            puts environment
          end
        RUBY

        expect_correction(<<~RUBY)
          def some_method
            environment = nil
            another_symbol
            {}
            puts environment
          end
        RUBY
      end
    end

    context 'when there are only less similar names' do
      it 'does not suggest any name' do
        expect_offense(<<~RUBY)
          def some_method
            enviromnent = {}
            ^^^^^^^^^^^ Useless assignment to variable - `enviromnent`.
            another_symbol
            puts envelope
          end
        RUBY

        expect_correction(<<~RUBY)
          def some_method
            {}
            another_symbol
            puts envelope
          end
        RUBY
      end
    end

    context "when there's a similar method invocation with explicit receiver" do
      it 'does not suggest any name' do
        expect_offense(<<~RUBY)
          def some_method
            enviromnent = {}
            ^^^^^^^^^^^ Useless assignment to variable - `enviromnent`.
            another_symbol
            puts self.environment
          end
        RUBY

        expect_correction(<<~RUBY)
          def some_method
            {}
            another_symbol
            puts self.environment
          end
        RUBY
      end
    end

    context "when there's a similar method invocation with arguments" do
      it 'does not suggest any name' do
        expect_offense(<<~RUBY)
          def some_method
            enviromnent = {}
            ^^^^^^^^^^^ Useless assignment to variable - `enviromnent`.
            another_symbol
            puts environment(1)
          end
        RUBY

        expect_correction(<<~RUBY)
          def some_method
            {}
            another_symbol
            puts environment(1)
          end
        RUBY
      end
    end

    context "when there's a similar name but it's in inner scope" do
      it 'does not suggest any name' do
        expect_offense(<<~RUBY)
          class SomeClass
            enviromnent = {}
            ^^^^^^^^^^^ Useless assignment to variable - `enviromnent`.

            def some_method(environment)
              puts environment
            end
          end
        RUBY

        expect_correction(<<~RUBY)
          class SomeClass
            {}

            def some_method(environment)
              puts environment
            end
          end
        RUBY
      end
    end
  end

  context 'inside a `case-match` node', :ruby27 do
    it 'does not register an offense when the variable is used' do
      expect_no_offenses(<<~RUBY)
        case '0'
        in String
          res = 1
        else
          res = 2
        end

        do_something(res)
      RUBY
    end
  end

  context 'when duplicate assignments in the loop body' do
    context 'while loop' do
      it 'registers an offense' do
        expect_offense(<<~RUBY)
          while
            foo = 1
            ^^^ Useless assignment to variable - `foo`.
            foo = 1
            p foo
          end
        RUBY

        expect_correction(<<~RUBY)
          while
            1
            foo = 1
            p foo
          end
        RUBY
      end
    end

    context 'while loop with parenthesized body' do
      it 'registers an offense' do
        expect_offense(<<~RUBY)
          while
            (
              foo = 1
              ^^^ Useless assignment to variable - `foo`.
              foo = 1
            )
            p foo
          end
        RUBY

        expect_correction(<<~RUBY)
          while
            (
              1
              foo = 1
            )
            p foo
          end
        RUBY
      end
    end
  end

  context 'when duplicate assignments in `if` branch inside a loop' do
    context 'while loop' do
      it 'does not register an offense' do
        expect_no_offenses(<<~RUBY)
          while
            if cond
              var += 1
            else
              var -= 1
            end
          end
        RUBY
      end
    end
  end

  context 'when duplicate assignments appear in `if` branch inside a loop and the variable is used outside `while` loop' do
    context 'while loop' do
      it 'does not register an offense' do
        expect_no_offenses(<<~RUBY)
          var = false
          while loop_cond
            if var
              var = false
              foo
            else
              var = true
              bar
            end
          end
        RUBY
      end
    end
  end

  context 'when duplicate assignments appear in nested `if` branches inside a loop and the variable is used outside `while` loop' do
    context 'while loop' do
      it 'does not register an offense' do
        expect_no_offenses(<<~RUBY)
          def parse_options
            index = -1
            while loop_cond
              index += 1

              if first_cond
                index += 1
              else
                if second_cond
                  index += 1
                else
                  if third_cond
                    index += 1
                  end
                end
              end
            end
          end
        RUBY
      end
    end
  end

  context 'when duplicate assignments in `rescue` branch with `retry`' do
    it 'does not register an offense' do
      expect_no_offenses(<<~RUBY)
        def testing
        rescue Foo
          attempts += 1
          retry
        rescue Bar
          attempts += 1
        end
      RUBY
    end
  end

  context 'when duplicate assignments in a case branch inside a loop' do
    context 'while loop' do
      it 'does not register an offense' do
        expect_no_offenses(<<~RUBY)
          while
            case
            when fizz then foo += 1
            when buzz then foo -= 1
            end
          end
        RUBY
      end
    end
  end

  context 'when duplicate assignments in a case-match branch inside a loop', :ruby27 do
    context 'while loop' do
      it 'does not register an offense' do
        expect_no_offenses(<<~RUBY)
          while
            case expr
            in fizz then foo += 1
            in buzz then foo -= 1
            end
          end
        RUBY
      end
    end
  end

  context 'when a variable is assigned before `break` in a loop and reassigned after it' do
    context 'while loop' do
      it 'does not register an offense' do
        expect_no_offenses(<<~RUBY)
          value = nil
          while cond
            value = first
            break if first_ok?

            value = second
            break
          end
          do_something(value)
        RUBY
      end
    end

    context 'for loop' do
      it 'does not register an offense' do
        expect_no_offenses(<<~RUBY)
          result = nil
          for item in items
            result = item
            break if item.odd?

            result = nil
          end
          do_something(result)
        RUBY
      end
    end

    context 'until loop with `next` in a post-condition loop' do
      it 'does not register an offense' do
        expect_no_offenses(<<~RUBY)
          value = nil
          begin
            value = first
            next if first_ok?

            value = second
          end until done?
          do_something(value)
        RUBY
      end
    end

    context 'when the `break` comes after the reassignment' do
      it 'registers an offense' do
        expect_offense(<<~RUBY)
          value = nil
          while cond
            value = first
            ^^^^^ Useless assignment to variable - `value`.
            value = second
            break if ok?
          end
          do_something(value)
        RUBY

        expect_correction(<<~RUBY)
          value = nil
          while cond
            first
            value = second
            break if ok?
          end
          do_something(value)
        RUBY
      end
    end

    context 'when the assignments and the `break` are inside a conditional in the loop' do
      it 'does not register an offense' do
        expect_no_offenses(<<~RUBY)
          value = nil
          while cond
            if foo?
              value = first
              break if first_ok?

              value = second
            end
          end
          do_something(value)
        RUBY
      end
    end

    context 'when the reassignment is interrupted by the `break`' do
      it 'does not register an offense' do
        expect_no_offenses(<<~RUBY)
          value = nil
          while cond
            value = first
            value = second || break
          end
          do_something(value)
        RUBY
      end
    end

    context 'when the variable is also reassigned right before the `break`' do
      it 'registers an offense' do
        expect_offense(<<~RUBY)
          value = nil
          while cond
            value = first
            ^^^^^ Useless assignment to variable - `value`.
            if foo?
              value = second
              break
            end
            value = third
          end
          do_something(value)
        RUBY

        expect_correction(<<~RUBY)
          value = nil
          while cond
            first
            if foo?
              value = second
              break
            end
            value = third
          end
          do_something(value)
        RUBY
      end
    end

    context 'when the variable is reassigned in the condition of the `break`' do
      it 'registers an offense' do
        expect_offense(<<~RUBY)
          value = nil
          while cond
            value = first
            ^^^^^ Useless assignment to variable - `value`.
            break if (value = second)
            value = third
          end
          do_something(value)
        RUBY

        expect_correction(<<~RUBY)
          value = nil
          while cond
            first
            break if (value = second)
            value = third
          end
          do_something(value)
        RUBY
      end
    end

    context 'when the variable is always reassigned after the loop left by the `break`' do
      it 'registers an offense' do
        expect_offense(<<~RUBY)
          value = nil
          while cond
            for item in items
              value = first
              ^^^^^ Useless assignment to variable - `value`.
              break if item.odd?
              value = second
            end
            value = third
          end
          do_something(value)
        RUBY

        expect_correction(<<~RUBY)
          value = nil
          while cond
            for item in items
              first
              break if item.odd?
              value = second
            end
            value = third
          end
          do_something(value)
        RUBY
      end
    end

    context 'when the `break` belongs to a block inside the loop' do
      it 'registers an offense' do
        expect_offense(<<~RUBY)
          value = nil
          while cond
            value = first
            ^^^^^ Useless assignment to variable - `value`.
            items.each { break }
            value = second
          end
          do_something(value)
        RUBY

        expect_correction(<<~RUBY)
          value = nil
          while cond
            first
            items.each { break }
            value = second
          end
          do_something(value)
        RUBY
      end
    end
  end

  context 'when a variable is assigned before `next` in a loop and reassigned after it' do
    it 'does not register an offense when the variable is referenced after the loop' do
      expect_no_offenses(<<~RUBY)
        kind = nil
        while cond
          kind = :flagged
          next if flagged?

          kind = :plain
        end
        do_something(kind)
      RUBY
    end

    it 'does not register an offense when the variable is referenced in the next iteration' do
      expect_no_offenses(<<~RUBY)
        state = :start
        while cond
          do_something(state)
          state = :skipped
          next if skip?

          state = :kept
        end
      RUBY
    end

    it 'does not register an offense when the variable is only conditionally reassigned before `next`' do
      expect_no_offenses(<<~RUBY)
        state = :start
        while cond
          do_something(state)
          state = :skipped
          state = :retried if retry?
          next if skip?

          state = :kept
        end
      RUBY
    end
  end

  context 'when a variable is assigned in loop body and used in loop condition' do
    it 'does not register an offense when variable is used directly in condition' do
      expect_no_offenses(<<~RUBY)
        keep_going = true
        while keep_going
          keep_going = false
          if rand < 0.5
            keep_going = true
          end
        end
      RUBY
    end

    it 'does not register an offense when variable is used in condition expression' do
      expect_no_offenses(<<~RUBY)
        try = 0
        while try < max_tries
          try += 1
          next if weak?
          try = 0
        end

        raise(CombinationPoolExhaustedError)
      RUBY
    end

    it 'does not register an offense when variable is used directly in condition inside a method' do
      expect_no_offenses(<<~RUBY)
        def foo
          keep_going = true
          while keep_going
            keep_going = false
            if rand < 0.5
              keep_going = true
            end
          end
        end
      RUBY
    end

    it 'does not register an offense when variable is used in condition expression inside a method' do
      expect_no_offenses(<<~RUBY)
        def generate_pin
          try = 0
          while try < max_tries
            try += 1
            next if weak?
            try = 0
          end

          raise(CombinationPoolExhaustedError)
        end
      RUBY
    end

    it 'registers an offense when the variable is assigned in a method defined in the loop' do
      expect_offense(<<~RUBY)
        x = 0
        while x < 10
          def helper
            x = 1
            ^ Useless assignment to variable - `x`.
          end
          x += 1
        end
      RUBY

      expect_correction(<<~RUBY)
        x = 0
        while x < 10
          def helper
            1
          end
          x += 1
        end
      RUBY
    end
  end
end
