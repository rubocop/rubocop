# frozen_string_literal: true

RSpec.describe RuboCop::Cop::Style::MethodCallWithArgsParentheses, :config do
  shared_examples 'endless methods' do |omit: false|
    context 'endless methods', :ruby30 do
      context 'with arguments' do
        it 'requires method calls to have parens' do
          expect_no_offenses(<<~RUBY)
            def x() = foo("bar")
          RUBY
        end
      end

      context 'without arguments' do
        if omit
          it 'registers an offense when there are parens' do
            expect_offense(<<~RUBY)
              def x() = foo()
                           ^^ Omit parentheses for method calls with arguments.
            RUBY

            expect_correction(<<~RUBY)
              def x() = foo#{trailing_whitespace}
            RUBY
          end

          it 'registers an offense for `defs` when there are parens' do
            expect_offense(<<~RUBY)
              def self.x() = foo()
                                ^^ Omit parentheses for method calls with arguments.
            RUBY

            expect_correction(<<~RUBY)
              def self.x() = foo#{trailing_whitespace}
            RUBY
          end
        else
          it 'does not register an offense when there are parens' do
            expect_no_offenses(<<~RUBY)
              def x() = foo()
            RUBY
          end

          it 'does not register an offense for `defs` when there are parens' do
            expect_no_offenses(<<~RUBY)
              def self.x() = foo()
            RUBY
          end
        end

        it 'does not register an offense when there are no parens' do
          expect_no_offenses(<<~RUBY)
            def x() = foo
          RUBY
        end

        it 'does not register an offense when there are arguments' do
          expect_no_offenses(<<~RUBY)
            def x() = foo(y)
          RUBY
        end

        it 'does not register an offense for `defs` when there are arguments' do
          expect_no_offenses(<<~RUBY)
            def self.x() = foo(y)
          RUBY
        end
      end
    end
  end

  context 'when EnforcedStyle is require_parentheses (default)' do
    it_behaves_like 'endless methods'

    it 'accepts no parens in method call without args' do
      expect_no_offenses('top.test')
    end

    it 'accepts parens in method call with args' do
      expect_no_offenses('top.test(a, b)')
    end

    it 'accepts parens in method call with do-end blocks' do
      expect_no_offenses(<<~RUBY)
        foo(:arg) do
          bar
        end
      RUBY
    end

    it 'registers an offense for method call without parens' do
      expect_offense(<<~RUBY)
        top.test a, b
        ^^^^^^^^^^^^^ Use parentheses for method calls with arguments.
      RUBY

      expect_correction(<<~RUBY)
        top.test(a, b)
      RUBY
    end

    it 'registers an offense when there is no space before a string argument' do
      expect_offense(<<~RUBY)
        obj.require"json"
        ^^^^^^^^^^^^^^^^^ Use parentheses for method calls with arguments.
      RUBY

      expect_correction(<<~RUBY)
        obj.require("json")
      RUBY
    end

    it 'registers an offense when there is no space before a symbol argument' do
      expect_offense(<<~RUBY)
        top.test:foo, bar
        ^^^^^^^^^^^^^^^^^ Use parentheses for method calls with arguments.
      RUBY

      expect_correction(<<~RUBY)
        top.test(:foo, bar)
      RUBY
    end

    it 'registers an offense for `yield` when there is no space before the argument' do
      expect_offense(<<~RUBY)
        def foo
          yield"bar"
          ^^^^^^^^^^ Use parentheses for method calls with arguments.
        end
      RUBY

      expect_correction(<<~RUBY)
        def foo
          yield("bar")
        end
      RUBY
    end

    it 'registers an offense when there are multiple spaces before a parenthesized argument' do
      expect_offense(<<~RUBY)
        top.test  (1..9)
        ^^^^^^^^^^^^^^^^ Use parentheses for method calls with arguments.
      RUBY

      expect_correction(<<~RUBY)
        top.test(1..9)
      RUBY
    end

    it 'registers an offense when a parenthesized argument follows a line continuation' do
      expect_offense(<<~'RUBY')
        top.test \
        ^^^^^^^^^^ Use parentheses for method calls with arguments.
          (1..9)
      RUBY

      expect_correction(<<~RUBY)
        top.test(1..9)
      RUBY
    end

    context 'when using safe navigation operator' do
      it 'registers an offense for method call without parens' do
        expect_offense(<<~RUBY)
          top&.test a, b
          ^^^^^^^^^^^^^^ Use parentheses for method calls with arguments.
        RUBY

        expect_correction(<<~RUBY)
          top&.test(a, b)
        RUBY
      end
    end

    it 'does not register an offense for a call with a `do`...`end` block in the arguments of a command call' do
      expect_no_offenses(<<~RUBY)
        foo bar, if baz
          obj.do_something qux do
          end
        end
      RUBY
    end

    it 'does not register an offense for a call with a numbered `do`...`end` block in the arguments of a command call' do
      expect_no_offenses(<<~RUBY)
        foo bar, k: if baz
          obj.do_something qux do
            _1
          end
        end
      RUBY
    end

    it 'registers an offense for a call with a `do`...`end` block in the arguments of a parenthesized call' do
      expect_offense(<<~RUBY)
        foo(bar, if baz
          obj.do_something qux do
          ^^^^^^^^^^^^^^^^^^^^ Use parentheses for method calls with arguments.
          end
        end)
      RUBY

      expect_correction(<<~RUBY)
        foo(bar, if baz
          obj.do_something(qux) do
          end
        end)
      RUBY
    end

    it 'registers an offense for a call with a `do`...`end` block in a block body in the arguments of a command call' do
      expect_offense(<<~RUBY)
        foo bar, -> do
          obj.do_something qux do
          ^^^^^^^^^^^^^^^^^^^^ Use parentheses for method calls with arguments.
          end
        end
      RUBY

      expect_correction(<<~RUBY)
        foo bar, -> do
          obj.do_something(qux) do
          end
        end
      RUBY
    end

    it 'registers an offense for a call with a `do`...`end` block as the value of a setter call' do
      expect_offense(<<~RUBY)
        obj.value = obj.do_something qux do
                    ^^^^^^^^^^^^^^^^^^^^ Use parentheses for method calls with arguments.
        end
      RUBY

      expect_correction(<<~RUBY)
        obj.value = obj.do_something(qux) do
        end
      RUBY
    end

    it 'does not register an offense for a call with a `do`...`end` block as the value of a setter call in the arguments of a command call' do
      expect_no_offenses(<<~RUBY)
        foo bar, if baz
          obj.value = obj.do_something qux do
          end
        end
      RUBY
    end

    it 'registers an offense for a call with a `do`...`end` block in the brackets of an index in the arguments of a command call' do
      expect_offense(<<~RUBY)
        foo bar, obj[if baz
          obj.do_something qux do
          ^^^^^^^^^^^^^^^^^^^^ Use parentheses for method calls with arguments.
          end
        end]
      RUBY

      expect_correction(<<~RUBY)
        foo bar, obj[if baz
          obj.do_something(qux) do
          end
        end]
      RUBY
    end

    it 'registers an offense for a call with a `do`...`end` block as the value of `break` in the arguments of a command call' do
      expect_offense(<<~RUBY)
        foo bar, while baz
          break obj.do_something qux do
                ^^^^^^^^^^^^^^^^^^^^ Use parentheses for method calls with arguments.
          end
        end
      RUBY

      expect_correction(<<~RUBY)
        foo bar, while baz
          break obj.do_something(qux) do
          end
        end
      RUBY
    end

    it 'registers an offense and keeps the parens of a grouped `and` expression argument' do
      expect_offense(<<~RUBY)
        top.test (a and b)
        ^^^^^^^^^^^^^^^^^^ Use parentheses for method calls with arguments.
      RUBY

      expect_correction(<<~RUBY)
        top.test((a and b))
      RUBY
    end

    it 'registers an offense and keeps the parens of a grouped `or` expression argument' do
      expect_offense(<<~RUBY)
        top.test (a or b)
        ^^^^^^^^^^^^^^^^^ Use parentheses for method calls with arguments.
      RUBY

      expect_correction(<<~RUBY)
        top.test((a or b))
      RUBY
    end

    it 'registers an offense and keeps the parens of a grouped `not` expression argument' do
      expect_offense(<<~RUBY)
        top.test (not a)
        ^^^^^^^^^^^^^^^^ Use parentheses for method calls with arguments.
      RUBY

      expect_correction(<<~RUBY)
        top.test((not a))
      RUBY
    end

    it 'registers an offense and keeps the parens of a grouped modifier `if` argument' do
      expect_offense(<<~RUBY)
        top.test (a if b)
        ^^^^^^^^^^^^^^^^^ Use parentheses for method calls with arguments.
      RUBY

      expect_correction(<<~RUBY)
        top.test((a if b))
      RUBY
    end

    it 'registers an offense and keeps the parens of a grouped modifier `while` argument' do
      expect_offense(<<~RUBY)
        top.test (a while b)
        ^^^^^^^^^^^^^^^^^^^^ Use parentheses for method calls with arguments.
      RUBY

      expect_correction(<<~RUBY)
        top.test((a while b))
      RUBY
    end

    it 'registers an offense and keeps the parens of a grouped `rescue` modifier argument' do
      expect_offense(<<~RUBY)
        top.test (a rescue b)
        ^^^^^^^^^^^^^^^^^^^^^ Use parentheses for method calls with arguments.
      RUBY

      expect_correction(<<~RUBY)
        top.test((a rescue b))
      RUBY
    end

    it 'registers an offense and keeps the parens of a grouped pattern match argument', :ruby30 do
      expect_offense(<<~RUBY)
        top.test (a in b)
        ^^^^^^^^^^^^^^^^^ Use parentheses for method calls with arguments.
      RUBY

      expect_correction(<<~RUBY)
        top.test((a in b))
      RUBY
    end

    it 'registers an offense and keeps the parens of a grouped multiple assignment argument' do
      expect_offense(<<~RUBY)
        top.test (a, b = 1, 2)
        ^^^^^^^^^^^^^^^^^^^^^^ Use parentheses for method calls with arguments.
      RUBY

      expect_correction(<<~RUBY)
        top.test((a, b = 1, 2))
      RUBY
    end

    it 'keeps the parentheses around a splatted assignment' do
      expect_offense(<<~RUBY)
        top.test (x = *items)
        ^^^^^^^^^^^^^^^^^^^^^ Use parentheses for method calls with arguments.
      RUBY

      expect_correction(<<~RUBY)
        top.test((x = *items))
      RUBY
    end

    it 'keeps the parentheses around an assignment with two values' do
      expect_offense(<<~RUBY)
        top&.test (record.key = 1, 2)
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use parentheses for method calls with arguments.
      RUBY

      expect_correction(<<~RUBY)
        top&.test((record.key = 1, 2))
      RUBY
    end

    it 'registers an offense and keeps the parens of a grouped multi-statement argument', :ruby33 do
      expect_offense(<<~RUBY)
        top.test (a; b)
        ^^^^^^^^^^^^^^^ Use parentheses for method calls with arguments.
      RUBY

      expect_correction(<<~RUBY)
        top.test((a; b))
      RUBY
    end

    it 'registers an offense and keeps the parens of a grouped argument with a semicolon', :ruby33 do
      expect_offense(<<~RUBY)
        top.test (a;)
        ^^^^^^^^^^^^^ Use parentheses for method calls with arguments.
        top.test (; a)
        ^^^^^^^^^^^^^^ Use parentheses for method calls with arguments.
      RUBY

      expect_correction(<<~RUBY)
        top.test((a;))
        top.test((; a))
      RUBY
    end

    it 'registers an offense and merges the parens of a grouped ternary argument' do
      expect_offense(<<~RUBY)
        top.test (a ? b : c)
        ^^^^^^^^^^^^^^^^^^^^ Use parentheses for method calls with arguments.
      RUBY

      expect_correction(<<~RUBY)
        top.test(a ? b : c)
      RUBY
    end

    it 'registers an offense for non-receiver method call without parens' do
      expect_offense(<<~RUBY)
        def foo
          test a, b
          ^^^^^^^^^ Use parentheses for method calls with arguments.
        end
      RUBY

      expect_correction(<<~RUBY)
        def foo
          test(a, b)
        end
      RUBY
    end

    it 'registers an offense for methods starting with capital without parens' do
      expect_offense(<<~RUBY)
        def foo
          Test a, b
          ^^^^^^^^^ Use parentheses for method calls with arguments.
        end
      RUBY

      expect_correction(<<~RUBY)
        def foo
          Test(a, b)
        end
      RUBY
    end

    it 'does not register an offense for superclass call without parens' do
      expect_no_offenses(<<~RUBY)
        def foo
          super a
        end
      RUBY
    end

    it 'registers no offense for superclass call without args' do
      expect_no_offenses('super')
    end

    it 'registers no offense for yield without args' do
      expect_no_offenses('yield')
    end

    it 'registers no offense for superclass call with parens' do
      expect_no_offenses('super(a)')
    end

    it 'registers an offense for yield without parens' do
      expect_offense(<<~RUBY)
        def foo
          yield a
          ^^^^^^^ Use parentheses for method calls with arguments.
        end
      RUBY

      expect_correction(<<~RUBY)
        def foo
          yield(a)
        end
      RUBY
    end

    it 'accepts no parens for operators' do
      expect_no_offenses('top.test + a')
    end

    it 'accepts no parens for setter methods' do
      expect_no_offenses('top.test = a')
    end

    it 'accepts no parens for unary operators' do
      expect_no_offenses('!test')
    end

    it 'autocorrects fully parenthesized args by removing space' do
      expect_offense(<<~RUBY)
        top.eq (1 + 2)
        ^^^^^^^^^^^^^^ Use parentheses for method calls with arguments.
      RUBY

      expect_correction(<<~RUBY)
        top.eq(1 + 2)
      RUBY
    end

    it 'autocorrects parenthesized args for local methods by removing space' do
      expect_offense(<<~RUBY)
        def foo
          eq (1 + 2)
          ^^^^^^^^^^ Use parentheses for method calls with arguments.
        end
      RUBY

      expect_correction(<<~RUBY)
        def foo
          eq(1 + 2)
        end
      RUBY
    end

    it 'autocorrects call with multiple args by adding braces' do
      expect_offense(<<~RUBY)
        def foo
          eq 1, (2 + 3)
          ^^^^^^^^^^^^^ Use parentheses for method calls with arguments.
          eq 1, 2, 3
          ^^^^^^^^^^ Use parentheses for method calls with arguments.
        end
      RUBY

      expect_correction(<<~RUBY)
        def foo
          eq(1, (2 + 3))
          eq(1, 2, 3)
        end
      RUBY
    end

    it 'autocorrects partially parenthesized args by adding needed braces' do
      expect_offense(<<~RUBY)
        top.eq (1 + 2) + 3
        ^^^^^^^^^^^^^^^^^^ Use parentheses for method calls with arguments.
      RUBY

      expect_correction(<<~RUBY)
        top.eq((1 + 2) + 3)
      RUBY
    end

    it 'autocorrects calls with multiple args by adding needed braces' do
      expect_offense(<<~RUBY)
        top.eq (1 + 2), 3
        ^^^^^^^^^^^^^^^^^ Use parentheses for method calls with arguments.
      RUBY

      expect_correction(<<~RUBY)
        top.eq((1 + 2), 3)
      RUBY
    end

    it 'autocorrects calls where arg is method call' do
      expect_offense(<<~RUBY)
        def my_method
          foo bar.baz(abc, xyz)
          ^^^^^^^^^^^^^^^^^^^^^ Use parentheses for method calls with arguments.
        end
      RUBY

      expect_correction(<<~RUBY)
        def my_method
          foo(bar.baz(abc, xyz))
        end
      RUBY
    end

    it 'autocorrects calls where multiple args are method calls' do
      expect_offense(<<~RUBY)
        def my_method
          foo bar.baz(abc, xyz), foo(baz)
          ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use parentheses for method calls with arguments.
        end
      RUBY

      expect_correction(<<~RUBY)
        def my_method
          foo(bar.baz(abc, xyz), foo(baz))
        end
      RUBY
    end

    it 'autocorrects calls where the argument node is a constant' do
      expect_offense(<<~RUBY)
        def my_method
          raise NotImplementedError
          ^^^^^^^^^^^^^^^^^^^^^^^^^ Use parentheses for method calls with arguments.
        end
      RUBY

      expect_correction(<<~RUBY)
        def my_method
          raise(NotImplementedError)
        end
      RUBY
    end

    it 'autocorrects calls where the argument node is a number' do
      expect_offense(<<~RUBY)
        def my_method
          sleep 1
          ^^^^^^^ Use parentheses for method calls with arguments.
        end
      RUBY

      expect_correction(<<~RUBY)
        def my_method
          sleep(1)
        end
      RUBY
    end

    context 'with AllowedMethods' do
      let(:cop_config) { { 'AllowedMethods' => %w[puts] } }

      it 'allow method listed in AllowedMethods' do
        expect_no_offenses('puts :test')
      end
    end

    context 'when inspecting macro methods' do
      let(:cop_config) { { 'IgnoreMacros' => 'true' } }

      context 'in a class body' do
        it 'does not register an offense' do
          expect_no_offenses(<<~RUBY)
            class Foo
              bar :baz
            end
          RUBY
        end
      end

      context 'in a module body' do
        it 'does not register an offense' do
          expect_no_offenses(<<~RUBY)
            module Foo
              bar :baz
            end
          RUBY
        end
      end
    end

    context 'AllowedPatterns' do
      let(:cop_config) { { 'AllowedPatterns' => %w[^assert ^refute] } }

      it 'ignored methods listed in AllowedPatterns' do
        expect_no_offenses('assert 2 == 2')
        expect_no_offenses('assert_equal 2, 2')
        expect_no_offenses('assert_match /^yes/i, result')

        expect_no_offenses('refute 2 == 3')
        expect_no_offenses('refute_equal 2, 3')
        expect_no_offenses('refute_match /^no/i, result')
      end
    end

    context 'with AllowedReceivers' do
      let(:cop_config) do
        { 'AllowedReceivers' => %w[Rails.logger ::Foo::Bar.baz logger @log self] }
      end

      it 'accepts calls on an allowed method chain receiver' do
        expect_no_offenses(<<~RUBY)
          Rails.logger.debug 'message'
          Rails.logger&.info 'message'
          ::Rails.logger.warn 'message'
        RUBY
      end

      it 'accepts calls on an allowed namespaced constant receiver' do
        expect_no_offenses(<<~RUBY)
          Foo::Bar.baz.qux 1
          ::Foo::Bar.baz.qux 1
        RUBY
      end

      it 'accepts calls on an allowed variable, method or `self` receiver' do
        expect_no_offenses(<<~RUBY)
          logger = Logger.new
          logger.debug 'message'
          @log.debug 'message'
          self.debug 'message'
        RUBY
      end

      it 'accepts calls on an allowed receiver that is a method call' do
        expect_no_offenses(<<~RUBY)
          logger.debug 'message'
        RUBY
      end

      it 'registers an offense for calls on receivers that only partially match' do
        expect_offense(<<~RUBY)
          Rails.application.logger.debug 'message'
          ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use parentheses for method calls with arguments.
          Rails.debug 'message'
          ^^^^^^^^^^^^^^^^^^^^^ Use parentheses for method calls with arguments.
          foo.logger.debug 'message'
          ^^^^^^^^^^^^^^^^^^^^^^^^^^ Use parentheses for method calls with arguments.
          Bar.baz.qux 1
          ^^^^^^^^^^^^^ Use parentheses for method calls with arguments.
          Rails.logger.debug.info 'message'
          ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use parentheses for method calls with arguments.
        RUBY

        expect_correction(<<~RUBY)
          Rails.application.logger.debug('message')
          Rails.debug('message')
          foo.logger.debug('message')
          Bar.baz.qux(1)
          Rails.logger.debug.info('message')
        RUBY
      end

      it 'registers an offense for calls without a receiver' do
        expect_offense(<<~RUBY)
          def foo
            logger 'message'
            ^^^^^^^^^^^^^^^^ Use parentheses for method calls with arguments.
          end
        RUBY

        expect_correction(<<~RUBY)
          def foo
            logger('message')
          end
        RUBY
      end
    end
  end

  context 'when EnforcedStyle is omit_parentheses' do
    let(:cop_config) { { 'EnforcedStyle' => 'omit_parentheses' } }

    it_behaves_like 'endless methods', omit: true

    context 'forwarded arguments in 2.7', :ruby27 do
      it 'accepts parens for forwarded arguments' do
        expect_no_offenses(<<~RUBY)
          def delegated_call(...)
            @proxy.call(...)
          end
        RUBY
      end
    end

    context 'forwarded arguments in 3.0', :ruby30 do
      it 'accepts parens for forwarded arguments' do
        expect_no_offenses(<<~RUBY)
          def method_missing(name, ...)
            @proxy.call(name, ...)
          end
        RUBY
      end
    end

    context 'numbered parameters in 2.7', :ruby27 do
      it 'accepts parens for braced numeric block calls' do
        expect_no_offenses(<<~RUBY)
          numblock.call(:arg) { _1 }
        RUBY
      end
    end

    context 'hash value omission in 3.1', :ruby31 do
      it 'registers an offense when last argument is a hash value omission' do
        expect_offense(<<~RUBY)
          foo(bar:, baz:)
             ^^^^^^^^^^^^ Omit parentheses for method calls with arguments.
        RUBY

        expect_correction(<<~RUBY)
          foo bar:, baz:
        RUBY
      end

      it 'does not register an offense when hash value omission with parentheses and using modifier form' do
        expect_no_offenses(<<~RUBY)
          do_something(value:) if condition
        RUBY
      end

      it 'registers and corrects an offense when explicit hash value with parentheses and using modifier form' do
        expect_offense(<<~RUBY)
          do_something(value: value) if condition
                      ^^^^^^^^^^^^^^ Omit parentheses for method calls with arguments.
        RUBY

        expect_correction(<<~RUBY)
          do_something value: value if condition
        RUBY
      end

      it 'does not register an offense when without parentheses call expr follows' do
        expect_no_offenses(<<~RUBY)
          foo value:
        RUBY
      end

      it 'registers an offense when with parentheses call expr follows' do
        # Require hash value omission be enclosed in parentheses to prevent the following issue:
        # https://bugs.ruby-lang.org/issues/18396.
        expect_offense(<<~RUBY)
          foo(value:)
          foo(arg)
             ^^^^^ Omit parentheses for method calls with arguments.
        RUBY

        expect_correction(<<~RUBY)
          foo(value:)
          foo arg
        RUBY
      end

      it 'registers an offense using assignment with parentheses call expr follows' do
        # Require hash value omission be enclosed in parentheses to prevent the following issue:
        # https://bugs.ruby-lang.org/issues/18396.
        expect_offense(<<~RUBY)
          var = foo(value:)
          foo(arg)
             ^^^^^ Omit parentheses for method calls with arguments.
        RUBY

        expect_correction(<<~RUBY)
          var = foo(value:)
          foo arg
        RUBY
      end

      it 'does not register an offense in conditionals' do
        expect_no_offenses(<<~RUBY)
          var =
            unless object.action(value:, other:)
              condition || other_condition
            end
        RUBY
      end

      it 'registers an offense in case_match multi-line branches' do
        expect_offense(<<~RUBY)
          case match
          in :pattern1
            foo(value:)
               ^^^^^^^^ Omit parentheses for method calls with arguments.
          in :pattern2
            bar(value:)
               ^^^^^^^^ Omit parentheses for method calls with arguments.
          end
        RUBY

        expect_correction(<<~RUBY)
          case match
          in :pattern1
            foo value:
          in :pattern2
            bar value:
          end
        RUBY
      end

      it 'does not register an offense in case_match single-line branches' do
        expect_no_offenses(<<~RUBY)
          case match
          in :pattern1 then foo(value:)
          in :pattern2 then bar(value:)
          end
        RUBY
      end

      it 'does not register an offense in case single-line branches' do
        expect_no_offenses(<<~RUBY)
          case match
          when /pattern1/ then foo(value:)
          when /pattern2/ then bar(value:)
          end
        RUBY
      end
    end

    context 'anonymous rest arguments in 3.2', :ruby32 do
      it 'does not register an offense when method calls to have parens' do
        expect_no_offenses(<<~RUBY)
          def foo(*)
            foo(*)
            do_something
          end
        RUBY
      end

      it 'does not register an offense when the anonymous rest argument is followed by other arguments' do
        expect_no_offenses(<<~RUBY)
          def foo(*)
            bar(*, baz: 1)
          end
        RUBY
      end
    end

    context 'anonymous keyword rest arguments in 3.2', :ruby32 do
      it 'does not register an offense when method calls to have parens' do
        expect_no_offenses(<<~RUBY)
          def foo(**)
            foo(**)
          end
        RUBY
      end

      it 'does not register an offense when forwarded keyword argument has additional nodes' do
        expect_no_offenses(<<~RUBY)
          def foo(**)
            foo(name: value, **)
          end
        RUBY
      end
    end

    it 'registers an offense for parens in method call without args' do
      trailing_whitespace = ' '

      expect_offense(<<~RUBY)
        top.test()
                ^^ Omit parentheses for method calls with arguments.
      RUBY

      expect_correction(<<~RUBY)
        top.test#{trailing_whitespace}
      RUBY
    end

    it 'removes empty multiline parentheses without continuing the line' do
      expect_offense(<<~RUBY)
        client.flush(
                    ^ Omit parentheses for method calls with arguments.
        ) # Before returning the connection.
      RUBY

      expect_correction(<<~RUBY)
        client.flush # Before returning the connection.
      RUBY
    end

    it 'registers an offense for multi-line method calls' do
      expect_offense(<<~RUBY)
        test(
            ^ Omit parentheses for method calls with arguments.
          foo: bar
        )
      RUBY

      expect_correction(<<~RUBY)
        test \\
          foo: bar

      RUBY
    end

    it 'does not register an offense for superclass call with parens' do
      expect_no_offenses(<<~RUBY)
        def foo
          super(a)
        end
      RUBY
    end

    it 'registers an offense for yield call with parens' do
      expect_offense(<<~RUBY)
        def foo
          yield(a)
               ^^^ Omit parentheses for method calls with arguments.
        end
      RUBY

      expect_correction(<<~RUBY)
        def foo
          yield a
        end
      RUBY
    end

    it 'registers an offense for parens in the last chain' do
      expect_offense(<<~RUBY)
        foo().bar(3).wait(4)
                         ^^^ Omit parentheses for method calls with arguments.
      RUBY

      expect_correction(<<~RUBY)
        foo().bar(3).wait 4
      RUBY
    end

    it 'registers an offense for parens in do-end blocks' do
      expect_offense(<<~RUBY)
        foo(:arg) do
           ^^^^^^ Omit parentheses for method calls with arguments.
          bar
        end
      RUBY

      expect_correction(<<~RUBY)
        foo :arg do
          bar
        end
      RUBY
    end

    it 'registers an offense for hashes in keyword values' do
      expect_offense(<<~RUBY)
        method_call(hash: {foo: :bar})
                   ^^^^^^^^^^^^^^^^^^^ Omit parentheses for method calls with arguments.
      RUBY

      expect_correction(<<~RUBY)
        method_call hash: {foo: :bar}
      RUBY
    end

    it 'registers an offense for %r regex literal as arguments' do
      expect_offense(<<~RUBY)
        method_call(%r{foo})
                   ^^^^^^^^^ Omit parentheses for method calls with arguments.
      RUBY

      expect_correction(<<~RUBY)
        method_call %r{foo}
      RUBY
    end

    it 'registers an offense for parens in string interpolation' do
      expect_offense(<<~'RUBY')
        "#{t('no.parens')}"
            ^^^^^^^^^^^^^ Omit parentheses for method calls with arguments.
      RUBY

      expect_correction(<<~'RUBY')
        "#{t 'no.parens'}"
      RUBY
    end

    it 'registers an offense in complex conditionals' do
      expect_offense(<<~RUBY)
        def foo
          if cond.present? && verify?(:something)
            h.do_with(kw: value)
                     ^^^^^^^^^^^ Omit parentheses for method calls with arguments.
          elsif cond.present? || verify?(:something_else)
            h.do_with(kw: value)
                     ^^^^^^^^^^^ Omit parentheses for method calls with arguments.
          elsif whatevs?
            h.do_with(kw: value)
                     ^^^^^^^^^^^ Omit parentheses for method calls with arguments.
          end
        end
      RUBY

      expect_correction(<<~RUBY)
        def foo
          if cond.present? && verify?(:something)
            h.do_with kw: value
          elsif cond.present? || verify?(:something_else)
            h.do_with kw: value
          elsif whatevs?
            h.do_with kw: value
          end
        end
      RUBY
    end

    it 'registers an offense in assignments' do
      expect_offense(<<~RUBY)
        foo = A::B.new(c)
                      ^^^ Omit parentheses for method calls with arguments.
        bar.foo = A::B.new(c)
                          ^^^ Omit parentheses for method calls with arguments.
        bar.foo(42).quux = A::B.new(c)
                                   ^^^ Omit parentheses for method calls with arguments.

        bar.foo(42).quux &&= A::B.new(c)
                                     ^^^ Omit parentheses for method calls with arguments.

        bar.foo(42).quux += A::B.new(c)
                                    ^^^ Omit parentheses for method calls with arguments.
      RUBY

      expect_correction(<<~RUBY)
        foo = A::B.new c
        bar.foo = A::B.new c
        bar.foo(42).quux = A::B.new c

        bar.foo(42).quux &&= A::B.new c

        bar.foo(42).quux += A::B.new c
      RUBY
    end

    it 'registers an offense for camel-case methods with arguments' do
      expect_offense(<<~RUBY)
        Array(:arg)
             ^^^^^^ Omit parentheses for method calls with arguments.
      RUBY

      expect_correction(<<~RUBY)
        Array :arg
      RUBY
    end

    it 'registers an offense in multi-line inheritance' do
      expect_offense(<<~RUBY)
        class Point < Struct.new(:x, :y)
                                ^^^^^^^^ Omit parentheses for method calls with arguments.
        end
      RUBY

      expect_correction(<<~RUBY)
        class Point < Struct.new :x, :y
        end
      RUBY
    end

    it 'registers an offense in calls inside braced blocks' do
      expect_offense(<<~RUBY)
        client.images(page: page) { |resource| Image.new(resource) }
                                                        ^^^^^^^^^^ Omit parentheses for method calls with arguments.
      RUBY

      expect_correction(<<~RUBY)
        client.images(page: page) { |resource| Image.new resource }
      RUBY
    end

    it 'registers an offense in calls inside braced numblocks', :ruby27 do
      expect_offense(<<~RUBY)
        client.images(page: page) { Image.new(_1) }
                                             ^^^^ Omit parentheses for method calls with arguments.
      RUBY

      expect_correction(<<~RUBY)
        client.images(page: page) { Image.new _1 }
      RUBY
    end

    it 'accepts parenthesized method calls before constant resolution' do
      expect_no_offenses(<<~RUBY)
        do_something(arg)::CONST
      RUBY
    end

    it 'accepts parens in single-line inheritance' do
      expect_no_offenses(<<-RUBY)
        class Point < Struct.new(:x, :y); end
      RUBY
    end

    it 'accepts no parens in method call without args' do
      expect_no_offenses('top.test')
    end

    it 'accepts no parens in method call with args' do
      expect_no_offenses('top.test 1, 2, foo: bar')
    end

    it 'accepts parens in default argument value calls' do
      expect_no_offenses(<<~RUBY)
        def regular(arg = default(42))
          nil
        end

        def seatle_style arg = default(42)
          nil
        end
      RUBY
    end

    it 'accepts parens in default keyword argument value calls' do
      expect_no_offenses(<<~RUBY)
        def regular(arg: default(42))
          nil
        end

        def seatle_style arg: default(42)
          nil
        end
      RUBY
    end

    it 'accepts parens in method args' do
      expect_no_offenses('top.test 1, 2, foo: bar(3)')
    end

    it 'accepts parens in nested method args' do
      expect_no_offenses('top.test 1, 2, foo: [bar(3)]')
    end

    it 'accepts parens in calls with hash as arg' do
      expect_no_offenses('top.test({foo: :bar})')
      expect_no_offenses('top.test({foo: :bar}.merge(baz: :maz))')
      expect_no_offenses('top.test(:first, {foo: :bar}.merge(baz: :maz))')
    end

    it 'accepts special lambda call syntax' do
      expect_no_offenses('thing.()')
    end

    it 'accepts parens in chained method calls' do
      expect_no_offenses('foo().bar(3).wait(4).it')
    end

    it 'accepts parens in chaining with operators' do
      expect_no_offenses('foo().bar(3).wait(4) + 4')
    end

    it 'accepts parens in blocks with braces' do
      expect_no_offenses('foo(1) { 2 }')
    end

    it 'accepts parens around argument values with blocks' do
      expect_no_offenses(<<~RUBY)
        Foo::Bar.find(pending.things.map { |t| t['code'] }.first)
      RUBY
    end

    it 'accepts parens around argument values with numblocks', :ruby27 do
      expect_no_offenses(<<~RUBY)
        Foo::Bar.find(pending.things.map { _1['code'] })
      RUBY
    end

    it 'accepts parens in array literal calls with blocks' do
      expect_no_offenses(<<~RUBY)
        [
          foo.bar.quux(:args) do
            pass
          end,
        ]
      RUBY
    end

    it 'accepts parens in array literal calls with numblocks' do
      expect_no_offenses(<<~RUBY)
        [
          foo.bar.quux(:args) do
            pass _1
          end,
        ]
      RUBY
    end

    it 'accepts parens in calls with logical operators' do
      expect_no_offenses('foo(a) && bar(b)')
      expect_no_offenses('foo(a) || bar(b)')
      expect_no_offenses(<<~RUBY)
        foo(a) || bar(b) do
          pass
        end
      RUBY
    end

    it 'accepts parens in calls with logical operator and numblock' do
      expect_no_offenses(<<~RUBY)
        foo(a) || bar(b) do
          pass _1
        end
      RUBY
    end

    it 'accepts parens in calls with args with logical operators' do
      expect_no_offenses('foo(a, b || c)')
      expect_no_offenses('foo a, b || c')
      expect_no_offenses('foo a, b(1) || c(2, d(3))')
    end

    it 'accepts parens in a call assigned to a variable before the `or` keyword', :ruby33 do
      expect_no_offenses(<<~RUBY)
        def foo
          x = bar(1) or return
        end
      RUBY
    end

    it 'accepts parens in a call assigned to a variable before the `and` keyword', :ruby33 do
      expect_no_offenses(<<~RUBY)
        def foo
          x = bar(1) and baz
        end
      RUBY
    end

    it 'accepts parens in a call assigned to an instance variable before the `or` keyword', :ruby33 do
      expect_no_offenses(<<~RUBY)
        def foo
          @x = bar(1) or return
        end
      RUBY
    end

    it 'accepts parens in a call assigned before the `or` keyword with an op-assign', :ruby33 do
      expect_no_offenses(<<~RUBY)
        def foo
          x = 0
          x += bar(1) or return
        end
      RUBY
    end

    it 'accepts parens in a call assigned with a setter before the `or` keyword', :ruby33 do
      expect_no_offenses(<<~RUBY)
        def foo
          a.b = bar(1) or return
        end
      RUBY
    end

    it 'accepts parens in a call assigned with a chained assignment before the `or` keyword', :ruby33 do
      expect_no_offenses(<<~RUBY)
        def foo
          x = y = bar(1) or return
        end
      RUBY
    end

    it 'accepts parens in literals with unary operators as first argument' do
      expect_no_offenses('foo(-1)')
      expect_no_offenses('foo(+1)')
      expect_no_offenses('foo(+"")')
      expect_no_offenses('foo(-"")')
      expect_no_offenses('foo(-1 + 3i)')
      expect_no_offenses('foo(+1 + 3i)')
      expect_no_offenses('foo(-3i)')
      expect_no_offenses('foo(+3i)')
      expect_no_offenses('foo(-1.3i)')
      expect_no_offenses('foo(+1.3i)')
    end

    it 'accepts parens in args splat' do
      expect_no_offenses('foo(*args)')
      expect_no_offenses('foo *args')
      expect_no_offenses('foo(**kwargs)')
      expect_no_offenses('foo **kwargs')
    end

    it 'accepts parens in slash regexp literal as argument' do
      expect_no_offenses('foo(/regexp/)')
    end

    it 'accepts parens in argument calls with braced blocks' do
      expect_no_offenses('foo(bar(:arg) { 42 })')
    end

    it 'accepts parens in implicit #to_proc' do
      expect_no_offenses('foo(&block)')
      expect_no_offenses('foo &block')
    end

    it 'accepts parens in yield argument method calls' do
      expect_no_offenses('yield File.basepath(path)')
      expect_no_offenses('yield path, File.basepath(path)')
    end

    it 'accepts parens in super calls with braced blocks' do
      expect_no_offenses('super(foo(bar)) { yield }')
    end

    it 'accepts parens in super without args' do
      expect_no_offenses('super()')
    end

    it 'accepts parens in super method calls as arguments' do
      expect_no_offenses('super foo(bar)')
    end

    it 'accepts parens in camel case method without args' do
      expect_no_offenses('Array()')
    end

    it 'accepts parens in ternary condition calls' do
      expect_no_offenses(<<-RUBY)
        foo.include?(bar) ? bar : quux
      RUBY
    end

    it 'accepts parens in args with ternary conditions' do
      expect_no_offenses(<<-RUBY)
        foo.include?(bar ? baz : quux)
      RUBY
    end

    it 'accepts parens in splat calls' do
      expect_no_offenses(<<-RUBY)
        foo(*bar(args))
        foo(**quux(args))
      RUBY
    end

    it 'accepts parens in block passing calls' do
      expect_no_offenses(<<-RUBY)
        foo(&method(:args))
      RUBY
    end

    it 'accepts parens in range literals' do
      expect_no_offenses(<<-RUBY)
        1..limit(n)
        1...limit(n)
      RUBY
    end

    context 'range literals' do
      it 'accepts parens when no end node and last argument' do
        expect_no_offenses(<<~RUBY)
          foo(2..)
          foo(1, 2...)
        RUBY
      end

      it 'registers an offense no end node and not last argument' do
        expect_offense(<<~RUBY)
          foo(2.., 1)
             ^^^^^^^^ Omit parentheses for method calls with arguments.
        RUBY

        expect_correction(<<~RUBY)
          foo 2.., 1
        RUBY
      end

      it 'accepts parens when no begin node and first argument' do
        expect_no_offenses(<<~RUBY)
          foo(..2, 1)
          foo(...2)
        RUBY
      end

      it 'registers an offense no begin node and not first argument' do
        expect_offense(<<~RUBY)
          foo(1, ..2)
             ^^^^^^^^ Omit parentheses for method calls with arguments.
        RUBY

        expect_correction(<<~RUBY)
          foo 1, ..2
        RUBY
      end
    end

    it 'accepts parens in assignment in conditions' do
      expect_no_offenses(<<-RUBY)
        case response = get("server/list")
        when server = response.take(1)
          if @size ||= server.take(:size)
            pass
          elsif @@image &&= server.take(:image)
            pass
          end
        end
      RUBY
    end

    it 'accepts parens in `when` clause is used to pass an argument' do
      expect_no_offenses(<<-RUBY)
        case condition
          when do_something(arg)
        end
      RUBY
    end

    it 'autocorrects single-line calls' do
      expect_offense(<<~RUBY)
        top.test(1, 2, foo: bar(3))
                ^^^^^^^^^^^^^^^^^^^ Omit parentheses for method calls with arguments.
      RUBY

      expect_correction(<<~RUBY)
        top.test 1, 2, foo: bar(3)
      RUBY
    end

    it 'autocorrects multi-line calls with trailing whitespace' do
      trailing_whitespace = ' '

      expect_offense(<<~RUBY)
        foo(#{trailing_whitespace}
           ^^ Omit parentheses for method calls with arguments.
          bar: 3
        )
      RUBY

      expect_correction(<<~RUBY)
        foo \\
          bar: 3

      RUBY
    end

    it 'autocorrects complex multi-line calls' do
      expect_offense(<<~RUBY)
        foo(arg,
           ^^^^^ Omit parentheses for method calls with arguments.
          option: true
        )
      RUBY

      expect_correction(<<~RUBY)
        foo arg,
          option: true

      RUBY
    end

    it 'accepts parens in chaining with safe operators' do
      expect_no_offenses('Something.find(criteria: given)&.field')
    end

    it 'accepts parens in operator method calls' do
      expect_no_offenses(<<~RUBY)
        data.[](value)
        data&.[](value)
        string.<<(even_more_string)
        ruby.==(good)
        ruby&.===(better)
      RUBY
    end

    # Ruby 2.7's one-line `in` pattern node type is `match-pattern`.
    it 'accepts parens in one-line `in` pattern matching', :ruby27 do
      expect_no_offenses(<<~RUBY)
        execute(query) in {elapsed:, sql_count:}
      RUBY
    end

    # Ruby 3.0's one-line `in` pattern node type is `match-pattern-p`.
    it 'accepts parens in one-line `in` pattern matching', :ruby30 do
      expect_no_offenses(<<~RUBY)
        execute(query) in {elapsed:, sql_count:}
      RUBY
    end

    # Ruby 3.0's one-line `=>` pattern node type is `match-pattern`.
    it 'accepts parens in one-line `=>` pattern matching', :ruby30 do
      expect_no_offenses(<<~RUBY)
        execute(query) => {elapsed:, sql_count:}
      RUBY
    end

    it 'accepts parens in a command assignment used as the value of one-line pattern matching', :ruby30 do
      expect_no_offenses(<<~RUBY)
        x = foo(bar) in baz
        x ||= foo(bar) in baz
        x += foo(bar) => baz
      RUBY
    end

    it 'registers an offense for parens in the body of a block assigned as the value of one-line pattern matching', :ruby30 do
      expect_offense(<<~RUBY)
        x = foo { bar(baz) } in qux
                     ^^^^^ Omit parentheses for method calls with arguments.
      RUBY

      expect_correction(<<~RUBY)
        x = foo { bar baz } in qux
      RUBY
    end

    context 'allowing parenthesis in chaining' do
      let(:cop_config) do
        {
          'EnforcedStyle' => 'omit_parentheses',
          'AllowParenthesesInChaining' => true
        }
      end

      it 'registers an offense for single-line chaining without previous parens' do
        expect_offense(<<~RUBY)
          Rails.convoluted.example.logger.error("something")
                                               ^^^^^^^^^^^^^ Omit parentheses for method calls with arguments.
        RUBY

        expect_correction(<<~RUBY)
          Rails.convoluted.example.logger.error "something"
        RUBY
      end

      it 'registers an offense for multi-line chaining without previous parens' do
        expect_offense(<<~RUBY)
          Rails
            .convoluted
            .example
            .logger
            .error("something")
                  ^^^^^^^^^^^^^ Omit parentheses for method calls with arguments.
        RUBY

        expect_correction(<<~RUBY)
          Rails
            .convoluted
            .example
            .logger
            .error "something"
        RUBY
      end

      it 'accepts no parens in the last call if previous calls with parens' do
        expect_no_offenses('foo().bar(3).wait 4')
      end

      it 'accepts parens when previously chained sends have numblocks', :ruby27 do
        expect_no_offenses(<<~RUBY)
          [a, b].map { _1.call 'something' }.uniq.join(' - ')
        RUBY
      end

      it 'accepts parens in the last call if any previous calls with parentheses' do
        expect_no_offenses('foo().bar(3).quux.wait(4)')
      end

      it 'accepts parens in empty hashes for arguments calls' do
        expect_no_offenses(<<~RUBY)
          params.should eq({})
        RUBY
      end
    end

    context 'when the reparse verification is skipped for an oversized scope' do
      before { stub_const('RuboCop::Cop::ReparsedEquivalence::MAX_VERIFICATION_FRAGMENT_SIZE', 0) }

      it 'accepts parens when a `do` block follows the closing parenthesis on its own line' do
        expect_no_offenses(<<~RUBY)
          Foo = Struct.new(
            :bar, :baz
          ) do
            def qux
            end
          end
        RUBY
      end

      it 'accepts parens when a modifier follows the closing parenthesis on its own line' do
        expect_no_offenses(<<~RUBY)
          do_something(
            :bar, :baz
          ) if qux
        RUBY
      end

      it 'registers an offense when only a comment follows the closing parenthesis on its own line' do
        expect_offense(<<~RUBY)
          do_something(
                      ^ Omit parentheses for method calls with arguments.
            :bar, :baz
          ) # comment
        RUBY

        expect_correction(<<~RUBY)
          do_something \\
            :bar, :baz
           # comment
        RUBY
      end

      it 'accepts parens when a comment follows the opening parenthesis' do
        expect_no_offenses(<<~RUBY)
          do_something( # comment
            :bar, :baz)
        RUBY
      end

      it 'accepts parens when a comment precedes the first argument on its own line' do
        expect_no_offenses(<<~RUBY)
          do_something(
            # comment
            :bar, :baz
          )
        RUBY
      end

      it 'accepts parens when the last argument has a trailing comma' do
        expect_no_offenses(<<~RUBY)
          do_something(
            :bar,
            :baz,
          )
        RUBY
      end

      it 'accepts parens when the sole argument is a parenthesized expression that can be merged' do
        expect_no_offenses(<<~RUBY)
          do_something((bar))
          obj.do_something((bar + baz))
        RUBY
      end

      it 'registers an offense when the sole argument is a parenthesized expression that cannot be merged' do
        expect_offense(<<~RUBY)
          do_something((bar or baz))
                      ^^^^^^^^^^^^^^ Omit parentheses for method calls with arguments.
        RUBY

        expect_correction(<<~RUBY)
          do_something (bar or baz)
        RUBY
      end

      it 'registers an offense when a parenthesized expression is not the sole argument' do
        expect_offense(<<~RUBY)
          do_something((bar), baz)
                      ^^^^^^^^^^^^ Omit parentheses for method calls with arguments.
        RUBY

        expect_correction(<<~RUBY)
          do_something (bar), baz
        RUBY
      end

      it 'registers an offense when a comma appears only in a comment after the last argument' do
        expect_offense(<<~RUBY)
          do_something(:bar, :baz # comment, with a comma
                      ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Omit parentheses for method calls with arguments.
          )
        RUBY

        expect_correction(<<~RUBY)
          do_something :bar, :baz # comment, with a comma

        RUBY
      end

      it 'registers an offense when a comment follows the first argument' do
        expect_offense(<<~RUBY)
          do_something(:bar, # comment
                      ^^^^^^^^^^^^^^^^ Omit parentheses for method calls with arguments.
            :baz)
        RUBY

        expect_correction(<<~RUBY)
          do_something :bar, # comment
            :baz
        RUBY
      end

      it 'registers an offense without a line continuation when the opening parenthesis of an argument ends the line' do
        expect_offense(<<~RUBY)
          if foo(bar(
                ^^^^^ Omit parentheses for method calls with arguments.
            baz))
            qux
          end
        RUBY

        expect_correction(<<~RUBY)
          if foo bar(
            baz)
            qux
          end
        RUBY
      end

      it 'registers an offense only for the outer call when an assignment used as an argument assigns a call' do
        expect_offense(<<~RUBY)
          do_something(x = bar(1))
                      ^^^^^^^^^^^^ Omit parentheses for method calls with arguments.
          do_something(x += bar(1))
                      ^^^^^^^^^^^^^ Omit parentheses for method calls with arguments.
          do_something(x ||= bar(1))
                      ^^^^^^^^^^^^^^ Omit parentheses for method calls with arguments.
          do_something(x.y = bar(1))
                      ^^^^^^^^^^^^^^ Omit parentheses for method calls with arguments.
          do_something(x = y = bar(1))
                      ^^^^^^^^^^^^^^^^ Omit parentheses for method calls with arguments.
          do_something(x = bar(1) rescue nil)
                      ^^^^^^^^^^^^^^^^^^^^^^^ Omit parentheses for method calls with arguments.
        RUBY

        expect_correction(<<~RUBY)
          do_something x = bar(1)
          do_something x += bar(1)
          do_something x ||= bar(1)
          do_something x.y = bar(1)
          do_something x = y = bar(1)
          do_something x = bar(1) rescue nil
        RUBY
      end

      it 'accepts parens for the value of an assignment with a block used as an argument' do
        expect_no_offenses(<<~RUBY)
          do_something(x = bar(1) do
          end)
        RUBY
      end

      it 'accepts parens for the value of an assignment used as an array element or a hash value' do
        expect_no_offenses(<<~RUBY)
          [x = bar(1)]
          { key: x = bar(1) }
        RUBY
      end

      it 'accepts parens for the value of an assignment used as an operand' do
        expect_no_offenses(<<~RUBY)
          foo && x = bar(1)
          not x = bar(1)
          1..x = bar(1)
        RUBY
      end

      it 'accepts parens for the value of an assignment used as a default argument' do
        expect_no_offenses(<<~RUBY)
          def foo(arg = x = bar(1))
          end
        RUBY
      end

      it 'accepts parens for the value of an assignment used as a `return` value' do
        expect_no_offenses(<<~RUBY)
          return x = bar(1)
        RUBY
      end

      it 'accepts parens for the value of an assignment used as the value of a multiple assignment' do
        expect_no_offenses(<<~RUBY)
          a, b = x = bar(1)
        RUBY
      end

      it 'registers an offense for the value of chained assignments used as a statement' do
        expect_offense(<<~RUBY)
          x = y += bar(1)
                      ^^^ Omit parentheses for method calls with arguments.
          a, b = bar(1)
                    ^^^ Omit parentheses for method calls with arguments.
        RUBY

        expect_correction(<<~RUBY)
          x = y += bar 1
          a, b = bar 1
        RUBY
      end
    end

    context 'allowing parens in multi-line calls' do
      let(:cop_config) do
        {
          'EnforcedStyle' => 'omit_parentheses',
          'AllowParenthesesInMultilineCall' => true
        }
      end

      it 'accepts parens for multi-line calls' do
        expect_no_offenses(<<~RUBY)
          test(
            foo: bar
          )
        RUBY
      end

      it 'accepts parens in argument calls with blocks' do
        expect_no_offenses(<<~RUBY)
          foo(
            bar.new(quux) do
              pass
            end
          )
        RUBY
      end

      it 'accepts parens in argument calls with numblocks' do
        expect_no_offenses(<<~RUBY)
          foo(
            bar.new(quux) do
              pass _1
            end
          )
        RUBY
      end

      it 'accepts parens in argument csend with blocks' do
        expect_no_offenses(<<~RUBY)
          foo(
            bar&.new(quux) do
              pass
            end
          )
        RUBY
      end

      it 'accepts parens in super argument call with blocks' do
        expect_no_offenses(<<~RUBY)
          super(
            bar.new(quux) do
              pass
            end
          )
        RUBY
      end

      it 'accepts parens in yield argument call with blocks' do
        expect_no_offenses(<<~RUBY)
          yield(
            bar.new(quux) do
              pass
            end
          )
        RUBY
      end
    end

    context 'allowing parens in camel-case methods' do
      let(:cop_config) do
        {
          'EnforcedStyle' => 'omit_parentheses',
          'AllowParenthesesInCamelCaseMethod' => true
        }
      end

      it 'accepts parens for camel-case method names' do
        expect_no_offenses('Array(nil)')
      end
    end
  end

  context 'allowing parens in string interpolation' do
    let(:cop_config) do
      {
        'EnforcedStyle' => 'omit_parentheses',
        'AllowParenthesesInStringInterpolation' => true
      }
    end

    it 'accepts parens for camel-case method names' do
      expect_no_offenses(<<~'RUBY')
        "#{t('this.is.good')}"
        "#{t 'this.is.also.good'}"
      RUBY
    end
  end

  context 'when inspecting macro methods with IncludedMacros' do
    let(:cop_config) { { 'IgnoreMacros' => 'true', 'IncludedMacros' => ['bar'] } }

    it_behaves_like 'endless methods'

    context 'in a class body' do
      it 'finds offense' do
        expect_offense(<<~RUBY)
          class Foo
            bar :abc
            ^^^^^^^^ Use parentheses for method calls with arguments.
          end
        RUBY

        expect_correction(<<~RUBY)
          class Foo
            bar(:abc)
          end
        RUBY
      end
    end

    context 'in a module body' do
      it 'finds offense' do
        expect_offense(<<~RUBY)
          module Foo
            bar :abc
            ^^^^^^^^ Use parentheses for method calls with arguments.
          end
        RUBY

        expect_correction(<<~RUBY)
          module Foo
            bar(:abc)
          end
        RUBY
      end
    end

    context 'for a macro not on the included list' do
      it 'allows' do
        expect_no_offenses(<<~RUBY)
          module Foo
            baz :abc
          end
        RUBY
      end
    end

    context 'for macros called within a block' do
      let(:cop_config) { { 'IgnoreMacros' => 'true', 'IncludedMacros' => ['assert_equal'] } }

      it 'finds offense' do
        expect_offense(<<~RUBY)
          class Foo
            test "description" do
              assert_equal 1, 1
              ^^^^^^^^^^^^^^^^^ Use parentheses for method calls with arguments.
            end
          end
        RUBY

        expect_correction(<<~RUBY)
          class Foo
            test "description" do
              assert_equal(1, 1)
            end
          end
        RUBY
      end
    end

    context 'for a macro in both IncludedMacros and AllowedMethods' do
      let(:cop_config) do
        {
          'IgnoreMacros' => 'true',
          'IncludedMacros' => ['bar'],
          'AllowedMethods' => ['bar']
        }
      end

      it 'allows' do
        expect_no_offenses(<<~RUBY)
          module Foo
            bar :abc
          end
        RUBY
      end
    end
  end

  context 'when inspecting macro methods with IncludedMacroPatterns' do
    let(:cop_config) do
      { 'IgnoreMacros' => 'true', 'IncludedMacroPatterns' => ['^assert', '^refute'] }
    end

    context 'in a class body' do
      it 'finds offense for methods matching patterns' do
        expect_offense(<<~RUBY)
          class Foo
            assert_equal 'expected', actual
            ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use parentheses for method calls with arguments.
            refute_nil value
            ^^^^^^^^^^^^^^^^ Use parentheses for method calls with arguments.
          end
        RUBY

        expect_correction(<<~RUBY)
          class Foo
            assert_equal('expected', actual)
            refute_nil(value)
          end
        RUBY
      end
    end

    context 'for macros called within a block' do
      it 'finds offense' do
        expect_offense(<<~RUBY)
          class Foo
            test "description" do
              assert_equal 1, 1
              ^^^^^^^^^^^^^^^^^ Use parentheses for method calls with arguments.
            end
          end
        RUBY

        expect_correction(<<~RUBY)
          class Foo
            test "description" do
              assert_equal(1, 1)
            end
          end
        RUBY
      end
    end

    context 'for a macro not matching included patterns' do
      it 'allows' do
        expect_no_offenses(<<~RUBY)
          class Foo
            has_many :posts
          end
        RUBY
      end
    end

    context 'for a macro in both IncludedMacroPatterns and AllowedMethods' do
      let(:cop_config) do
        {
          'IgnoreMacros' => 'true',
          'IncludedMacroPatterns' => ['^assert'],
          'AllowedMethods' => ['assert_equal']
        }
      end

      it 'allows' do
        expect_no_offenses(<<~RUBY)
          class Foo
            assert_equal 'test', result
          end
        RUBY
      end
    end
  end
end
