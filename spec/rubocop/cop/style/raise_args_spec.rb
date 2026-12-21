# frozen_string_literal: true

RSpec.describe RuboCop::Cop::Style::RaiseArgs, :config do
  context 'when enforced style is compact' do
    let(:cop_config) { { 'EnforcedStyle' => 'compact' } }

    context 'with a raise with 2 args' do
      it 'reports an offense' do
        expect_offense(<<~RUBY)
          raise RuntimeError, msg
          ^^^^^^^^^^^^^^^^^^^^^^^ Provide an exception object as an argument to `raise`.
        RUBY

        expect_correction(<<~RUBY)
          raise RuntimeError.new(msg)
        RUBY
      end
    end

    context 'with a raise with 2 args and a heredoc message' do
      it 'reports an offense and keeps the heredoc body' do
        expect_offense(<<~RUBY)
          raise(
          ^^^^^^ Provide an exception object as an argument to `raise`.
            RuntimeError,
            <<~MSG.strip
              text
            MSG
          )
        RUBY

        expect_correction(<<~RUBY)
          raise(
            RuntimeError.new(<<~MSG.strip)
              text
            MSG
          )
        RUBY
      end

      it 'reports an offense and keeps the heredoc body without parentheses' do
        expect_offense(<<~RUBY)
          raise RuntimeError, <<~MSG
          ^^^^^^^^^^^^^^^^^^^^^^^^^^ Provide an exception object as an argument to `raise`.
            text
          MSG
        RUBY

        expect_correction(<<~RUBY)
          raise RuntimeError.new(<<~MSG)
            text
          MSG
        RUBY
      end

      it 'reports an offense and keeps the receiver of a non-`new` exception class call' do
        expect_offense(<<~RUBY)
          raise(e.class, <<~MSG)
          ^^^^^^^^^^^^^^^^^^^^^^ Provide an exception object as an argument to `raise`.
            text
          MSG
        RUBY

        expect_correction(<<~RUBY)
          raise(e.class.new(<<~MSG))
            text
          MSG
        RUBY
      end
    end

    context 'with a raise with 2 args and exception object is assigned to a local variable' do
      it 'reports an offense' do
        expect_offense(<<~RUBY)
          raise error_class, msg
          ^^^^^^^^^^^^^^^^^^^^^^ Provide an exception object as an argument to `raise`.
        RUBY

        expect_correction(<<~RUBY)
          raise error_class.new(msg)
        RUBY
      end
    end

    context 'with a raise with exception instantiation and message arguments' do
      it 'reports an offense' do
        expect_offense(<<~RUBY)
          raise FooError.new, message
          ^^^^^^^^^^^^^^^^^^^^^^^^^^^ Provide an exception object as an argument to `raise`.
        RUBY

        expect_correction(<<~RUBY)
          raise FooError.new(message)
        RUBY
      end
    end

    context 'with a raise with an exception class returned by a method call' do
      it 'reports an offense' do
        expect_offense(<<~RUBY)
          raise e.class, message
          ^^^^^^^^^^^^^^^^^^^^^^ Provide an exception object as an argument to `raise`.
        RUBY

        expect_correction(<<~RUBY)
          raise e.class.new(message)
        RUBY
      end
    end

    context 'with a raise with an instantiation of an exception class returned by a method call' do
      it 'reports an offense' do
        expect_offense(<<~RUBY)
          raise e.class.new, message
          ^^^^^^^^^^^^^^^^^^^^^^^^^^ Provide an exception object as an argument to `raise`.
        RUBY

        expect_correction(<<~RUBY)
          raise e.class.new(message)
        RUBY
      end
    end

    context 'when used in a ternary expression' do
      it 'registers an offense and autocorrects' do
        expect_offense(<<~RUBY)
          foo ? raise(Ex, 'error') : bar
                ^^^^^^^^^^^^^^^^^^ Provide an exception object as an argument to `raise`.
        RUBY

        expect_correction(<<~RUBY)
          foo ? raise(Ex.new('error')) : bar
        RUBY
      end
    end

    context 'when used in a logical and expression' do
      it 'registers an offense and autocorrects' do
        expect_offense(<<~RUBY)
          bar && raise(Ex, 'error')
                 ^^^^^^^^^^^^^^^^^^ Provide an exception object as an argument to `raise`.
        RUBY

        expect_correction(<<~RUBY)
          bar && raise(Ex.new('error'))
        RUBY
      end
    end

    context 'when used in a logical or expression' do
      it 'registers an offense and autocorrects' do
        expect_offense(<<~RUBY)
          bar || raise(Ex, 'error')
                 ^^^^^^^^^^^^^^^^^^ Provide an exception object as an argument to `raise`.
        RUBY

        expect_correction(<<~RUBY)
          bar || raise(Ex.new('error'))
        RUBY
      end
    end

    context 'when the raise is parenthesized inside parentheses' do
      it 'registers an offense and keeps the parentheses of the raise' do
        expect_offense(<<~RUBY)
          bar || (raise(Ex, 'error'))
                  ^^^^^^^^^^^^^^^^^^ Provide an exception object as an argument to `raise`.
        RUBY

        expect_correction(<<~RUBY)
          bar || (raise(Ex.new('error')))
        RUBY
      end
    end

    context 'with correct + opposite' do
      it 'reports an offense' do
        expect_offense(<<~RUBY)
          if a
            raise RuntimeError, msg
            ^^^^^^^^^^^^^^^^^^^^^^^ Provide an exception object as an argument to `raise`.
          else
            raise Ex.new(msg)
          end
        RUBY

        expect_correction(<<~RUBY)
          if a
            raise RuntimeError.new(msg)
          else
            raise Ex.new(msg)
          end
        RUBY
      end

      it 'reports multiple offenses' do
        expect_offense(<<~RUBY)
          if a
            raise RuntimeError, msg
            ^^^^^^^^^^^^^^^^^^^^^^^ Provide an exception object as an argument to `raise`.
          elsif b
            raise Ex.new(msg)
          else
            raise ArgumentError, msg
            ^^^^^^^^^^^^^^^^^^^^^^^^ Provide an exception object as an argument to `raise`.
          end
        RUBY

        expect_correction(<<~RUBY)
          if a
            raise RuntimeError.new(msg)
          elsif b
            raise Ex.new(msg)
          else
            raise ArgumentError.new(msg)
          end
        RUBY
      end
    end

    context 'with a raise with 3 args' do
      it 'reports an offense' do
        expect_offense(<<~RUBY)
          raise RuntimeError, msg, caller
          ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Provide an exception object as an argument to `raise`.
        RUBY

        expect_no_corrections
      end
    end

    it 'accepts a raise with msg argument' do
      expect_no_offenses('raise msg')
    end

    it 'accepts a raise with an exception argument' do
      expect_no_offenses('raise Ex.new(msg)')
    end

    it 'accepts exception constructor with keyword arguments and message argument' do
      expect_no_offenses('raise MyKwArgError.new(a: 1, b: 2), message')
    end

    it 'accepts exception constructor with positional arguments and message argument' do
      expect_no_offenses('raise MyError.new(code), message')
    end

    it 'registers an offense and corrects a raise nested in the arguments of another raise' do
      expect_offense(<<~'RUBY')
        raise Foo, "#{fetch { raise Bar, 'bad' }}"
                              ^^^^^^^^^^^^^^^^ Provide an exception object as an argument to `raise`.
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Provide an exception object as an argument to `raise`.
      RUBY

      expect_correction(<<~'RUBY')
        raise Foo.new("#{fetch { raise Bar.new('bad') }}")
      RUBY
    end
  end

  context 'when enforced style is exploded' do
    let(:cop_config) { { 'EnforcedStyle' => 'exploded' } }

    context 'with a raise with exception object' do
      context 'with one argument' do
        it 'reports an offense' do
          expect_offense(<<~RUBY)
            raise Ex.new(msg)
            ^^^^^^^^^^^^^^^^^ Provide an exception class and message as arguments to `raise`.
          RUBY

          expect_correction(<<~RUBY)
            raise Ex, msg
          RUBY
        end
      end

      context 'with a method call without parentheses as the message' do
        it 'registers an offense and adds parentheses to the method call' do
          expect_offense(<<~RUBY)
            raise Ex.new(I18n.t 'errors.message', name: name)
            ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Provide an exception class and message as arguments to `raise`.
          RUBY

          expect_correction(<<~RUBY)
            raise Ex, I18n.t('errors.message', name: name)
          RUBY
        end

        it 'registers an offense and adds parentheses when `raise` is parenthesized' do
          expect_offense(<<~RUBY)
            raise(Ex.new(translator&.t 'errors.message'))
            ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Provide an exception class and message as arguments to `raise`.
          RUBY

          expect_correction(<<~RUBY)
            raise(Ex, translator&.t('errors.message'))
          RUBY
        end

        it 'registers an offense, adds parentheses, and keeps a heredoc body' do
          expect_offense(<<~RUBY)
            raise Ex.new(format <<~MSG, name: name)
            ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Provide an exception class and message as arguments to `raise`.
              %<name>s failed
            MSG
          RUBY

          expect_correction(<<~RUBY)
            raise Ex, format(<<~MSG, name: name)
              %<name>s failed
            MSG
          RUBY
        end

        it 'registers an offense and adds parentheses to `super`' do
          expect_offense(<<~RUBY)
            raise Ex.new(super msg)
            ^^^^^^^^^^^^^^^^^^^^^^^ Provide an exception class and message as arguments to `raise`.
          RUBY

          expect_correction(<<~RUBY)
            raise Ex, super(msg)
          RUBY
        end

        it 'registers an offense and adds parentheses to `yield`' do
          expect_offense(<<~RUBY)
            raise Ex.new(yield msg)
            ^^^^^^^^^^^^^^^^^^^^^^^ Provide an exception class and message as arguments to `raise`.
          RUBY

          expect_correction(<<~RUBY)
            raise Ex, yield(msg)
          RUBY
        end

        it 'registers an offense and adds parentheses when `new` has no parentheses' do
          expect_offense(<<~RUBY)
            raise Ex.new foo 'x'
            ^^^^^^^^^^^^^^^^^^^^ Provide an exception class and message as arguments to `raise`.
          RUBY

          expect_correction(<<~RUBY)
            raise Ex, foo('x')
          RUBY
        end

        it 'registers an offense, adds parentheses, and keeps a comment between the arguments' do
          expect_offense(<<~RUBY)
            raise Ex.new(foo a, # comment
            ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Provide an exception class and message as arguments to `raise`.
                             b)
          RUBY

          expect_correction(<<~RUBY)
            raise Ex, foo(a, # comment
                             b)
          RUBY
        end
      end

      it 'registers an offense and does not add parentheses to an operator call' do
        expect_offense(<<~RUBY)
          raise Ex.new('%s failed' % name)
          ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Provide an exception class and message as arguments to `raise`.
        RUBY

        expect_correction(<<~RUBY)
          raise Ex, '%s failed' % name
        RUBY
      end

      context 'with a heredoc message' do
        it 'reports an offense and keeps the heredoc body' do
          expect_offense(<<~RUBY)
            raise(
            ^^^^^^ Provide an exception class and message as arguments to `raise`.
              RuntimeError.new(<<~MSG.strip)
                text
              MSG
            )
          RUBY

          expect_correction(<<~RUBY)
            raise(
              RuntimeError, <<~MSG.strip
                text
              MSG
            )
          RUBY
        end

        it 'reports an offense and keeps the heredoc body with a leading dot `new`' do
          expect_offense(<<~RUBY)
            raise(Foo
            ^^^^^^^^^ Provide an exception class and message as arguments to `raise`.
              .new(<<~MSG))
              text
            MSG
          RUBY

          expect_correction(<<~RUBY)
            raise(Foo, <<~MSG)
              text
            MSG
          RUBY
        end

        it 'reports an offense and removes the trailing comma after the heredoc' do
          expect_offense(<<~RUBY)
            raise ArgumentError.new(
            ^^^^^^^^^^^^^^^^^^^^^^^^ Provide an exception class and message as arguments to `raise`.
              <<~MSG.strip,
                text
              MSG
            )
          RUBY

          expect_correction(<<~RUBY)
            raise ArgumentError, <<~MSG.strip
                text
              MSG

          RUBY
        end

        it 'reports an offense and removes the trailing comma and the space before it after the heredoc' do
          expect_offense(<<~RUBY)
            raise ArgumentError.new(
            ^^^^^^^^^^^^^^^^^^^^^^^^ Provide an exception class and message as arguments to `raise`.
              <<~MSG.strip ,
                text
              MSG
            )
          RUBY

          expect_correction(<<~RUBY)
            raise ArgumentError, <<~MSG.strip
                text
              MSG

          RUBY
        end

        it 'reports an offense and removes the trailing comma after the heredoc with parentheses' do
          expect_offense(<<~RUBY)
            raise(ArgumentError.new(<<~MSG,))
            ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Provide an exception class and message as arguments to `raise`.
              text
            MSG
          RUBY

          expect_correction(<<~RUBY)
            raise(ArgumentError, <<~MSG)
              text
            MSG
          RUBY
        end

        it 'reports an offense and keeps the heredoc body without parentheses' do
          expect_offense(<<~RUBY)
            raise ArgumentError.new(
            ^^^^^^^^^^^^^^^^^^^^^^^^ Provide an exception class and message as arguments to `raise`.
              <<~MSG
                text
              MSG
            )
          RUBY

          expect_correction(<<~RUBY)
            raise ArgumentError, <<~MSG
                text
              MSG

          RUBY
        end
      end

      context 'with no arguments' do
        it 'reports an offense' do
          expect_offense(<<~RUBY)
            raise Ex.new
            ^^^^^^^^^^^^ Provide an exception class and message as arguments to `raise`.
          RUBY

          expect_correction(<<~RUBY)
            raise Ex
          RUBY
        end
      end

      context 'when used in a ternary expression' do
        it 'registers an offense and autocorrects' do
          expect_offense(<<~RUBY)
            foo ? raise(Ex.new('error')) : bar
                  ^^^^^^^^^^^^^^^^^^^^^^ Provide an exception class and message as arguments to `raise`.
          RUBY

          expect_correction(<<~RUBY)
            foo ? raise(Ex, 'error') : bar
          RUBY
        end
      end

      context 'when used in a logical and expression' do
        it 'registers an offense and autocorrects' do
          expect_offense(<<~RUBY)
            bar && raise(Ex.new('error'))
                   ^^^^^^^^^^^^^^^^^^^^^^ Provide an exception class and message as arguments to `raise`.
          RUBY

          expect_correction(<<~RUBY)
            bar && raise(Ex, 'error')
          RUBY
        end
      end

      context 'when used in a logical or expression' do
        it 'registers an offense and autocorrects' do
          expect_offense(<<~RUBY)
            bar || raise(Ex.new('error'))
                   ^^^^^^^^^^^^^^^^^^^^^^ Provide an exception class and message as arguments to `raise`.
          RUBY

          expect_correction(<<~RUBY)
            bar || raise(Ex, 'error')
          RUBY
        end
      end

      context 'when the raise is parenthesized inside parentheses' do
        it 'registers an offense and keeps the parentheses of the raise' do
          expect_offense(<<~RUBY)
            bar || (raise(Ex.new('error')))
                    ^^^^^^^^^^^^^^^^^^^^^^ Provide an exception class and message as arguments to `raise`.
          RUBY

          expect_correction(<<~RUBY)
            bar || (raise(Ex, 'error'))
          RUBY
        end
      end

      context 'when used as a method argument' do
        it 'registers an offense and autocorrects' do
          expect_offense(<<~RUBY)
            foo bar, raise(Ex.new('error'))
                     ^^^^^^^^^^^^^^^^^^^^^^ Provide an exception class and message as arguments to `raise`.
          RUBY

          expect_correction(<<~RUBY)
            foo bar, raise(Ex, 'error')
          RUBY
        end
      end

      context 'when used as a method receiver' do
        it 'registers an offense and autocorrects' do
          expect_offense(<<~RUBY)
            raise(Ex.new('error')).foo
            ^^^^^^^^^^^^^^^^^^^^^^ Provide an exception class and message as arguments to `raise`.
          RUBY

          expect_correction(<<~RUBY)
            raise(Ex, 'error').foo
          RUBY
        end
      end

      context 'when used as an array element' do
        it 'registers an offense and autocorrects' do
          expect_offense(<<~RUBY)
            [raise(Ex.new('error'))]
             ^^^^^^^^^^^^^^^^^^^^^^ Provide an exception class and message as arguments to `raise`.
          RUBY

          expect_correction(<<~RUBY)
            [raise(Ex, 'error')]
          RUBY
        end
      end

      context 'when used as a hash value' do
        it 'registers an offense and autocorrects' do
          expect_offense(<<~RUBY)
            { foo: raise(Ex.new('error')) }
                   ^^^^^^^^^^^^^^^^^^^^^^ Provide an exception class and message as arguments to `raise`.
          RUBY

          expect_correction(<<~RUBY)
            { foo: raise(Ex, 'error') }
          RUBY
        end
      end

      context 'when used as the body of an endless method passed as an argument', :ruby30 do
        it 'registers an offense and autocorrects' do
          expect_offense(<<~RUBY)
            private def foo = raise(Ex.new('error'))
                              ^^^^^^^^^^^^^^^^^^^^^^ Provide an exception class and message as arguments to `raise`.
          RUBY

          expect_correction(<<~RUBY)
            private def foo = raise(Ex, 'error')
          RUBY
        end
      end

      context 'when used as the body of an endless singleton method', :ruby30 do
        it 'registers an offense and autocorrects' do
          expect_offense(<<~RUBY)
            private def self.foo = raise(Ex.new('error'))
                                   ^^^^^^^^^^^^^^^^^^^^^^ Provide an exception class and message as arguments to `raise`.
          RUBY

          expect_correction(<<~RUBY)
            private def self.foo = raise(Ex, 'error')
          RUBY
        end
      end

      context 'when used as an argument of `super`' do
        it 'registers an offense and autocorrects' do
          expect_offense(<<~RUBY)
            super bar, raise(Ex.new('error'))
                       ^^^^^^^^^^^^^^^^^^^^^^ Provide an exception class and message as arguments to `raise`.
          RUBY

          expect_correction(<<~RUBY)
            super bar, raise(Ex, 'error')
          RUBY
        end
      end

      context 'when used as an argument of `yield`' do
        it 'registers an offense and autocorrects' do
          expect_offense(<<~RUBY)
            yield bar, raise(Ex.new('error'))
                       ^^^^^^^^^^^^^^^^^^^^^^ Provide an exception class and message as arguments to `raise`.
          RUBY

          expect_correction(<<~RUBY)
            yield bar, raise(Ex, 'error')
          RUBY
        end
      end

      context 'when used as the body of an endless method', :ruby30 do
        it 'registers an offense and autocorrects' do
          expect_offense(<<~RUBY)
            def foo = raise(Ex.new('error'))
                      ^^^^^^^^^^^^^^^^^^^^^^ Provide an exception class and message as arguments to `raise`.
          RUBY

          expect_correction(<<~RUBY)
            def foo = raise(Ex, 'error')
          RUBY
        end
      end
    end

    context 'with opposite + correct' do
      it 'reports an offense for opposite + correct' do
        expect_offense(<<~RUBY)
          if a
            raise RuntimeError, msg
          else
            raise Ex.new(msg)
            ^^^^^^^^^^^^^^^^^ Provide an exception class and message as arguments to `raise`.
          end
        RUBY

        expect_correction(<<~RUBY)
          if a
            raise RuntimeError, msg
          else
            raise Ex, msg
          end
        RUBY
      end

      it 'reports multiple offenses' do
        expect_offense(<<~RUBY)
          if a
            raise RuntimeError, msg
          elsif b
            raise Ex.new(msg)
            ^^^^^^^^^^^^^^^^^ Provide an exception class and message as arguments to `raise`.
          else
            raise ArgumentError.new(msg)
            ^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Provide an exception class and message as arguments to `raise`.
          end
        RUBY

        expect_correction(<<~RUBY)
          if a
            raise RuntimeError, msg
          elsif b
            raise Ex, msg
          else
            raise ArgumentError, msg
          end
        RUBY
      end
    end

    context 'when an exception object is assigned to a local variable' do
      it 'autocorrects to exploded style' do
        expect_offense(<<~RUBY)
          def do_something
            klass = RuntimeError
            raise klass.new('hi')
            ^^^^^^^^^^^^^^^^^^^^^ Provide an exception class and message as arguments to `raise`.
          end
        RUBY

        expect_correction(<<~RUBY)
          def do_something
            klass = RuntimeError
            raise klass, 'hi'
          end
        RUBY
      end
    end

    context 'when exception type is in AllowedCompactTypes' do
      before do
        stub_const('Ex1', StandardError)
        stub_const('Ex2', StandardError)
      end

      let(:cop_config) { { 'EnforcedStyle' => 'exploded', 'AllowedCompactTypes' => ['Ex1'] } }

      it 'accepts exception constructor with no arguments' do
        expect_no_offenses('raise Ex1.new')
      end

      context 'with one argument' do
        it 'accepts exception constructor' do
          expect_no_offenses('raise Ex1.new(msg)')
        end
      end

      context 'with more than one argument' do
        it 'accepts exception constructor' do
          expect_no_offenses('raise Ex1.new(arg1, arg2)')
        end
      end
    end

    it 'accepts exception constructor with more than 1 argument' do
      expect_no_offenses('raise MyCustomError.new(a1, a2, a3)')
    end

    it 'accepts exception constructor with keyword arguments' do
      expect_no_offenses('raise MyKwArgError.new(a: 1, b: 2)')
    end

    it 'accepts a raise with splatted arguments' do
      expect_no_offenses('raise MyCustomError.new(*args)')
    end

    context 'when Ruby >= 3.2', :ruby32 do
      it 'accepts a raise with anonymous splatted arguments' do
        expect_no_offenses('def foo(*) raise MyCustomError.new(*) end')
      end

      it 'accepts a raise with anonymous keyword splatted arguments' do
        expect_no_offenses('def foo(**) raise MyCustomError.new(**) end')
      end
    end

    context 'when Ruby >= 27', :ruby27 do
      it 'accepts a raise with triple dot forwarding' do
        expect_no_offenses('def foo(...) raise MyCustomError.new(...) end')
      end
    end

    it 'ignores a raise with an exception argument' do
      expect_no_offenses('raise Ex.new(entity), message')
    end

    it 'accepts a raise with 3 args' do
      expect_no_offenses('raise RuntimeError, msg, caller')
    end

    it 'accepts a raise with 2 args' do
      expect_no_offenses('raise RuntimeError, msg')
    end

    it 'registers an offense and corrects a raise nested in the arguments of another raise' do
      expect_offense(<<~'RUBY')
        raise Foo.new("#{fetch { raise Bar.new('bad') }}")
                                 ^^^^^^^^^^^^^^^^^^^^ Provide an exception class and message as arguments to `raise`.
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Provide an exception class and message as arguments to `raise`.
      RUBY

      expect_correction(<<~'RUBY')
        raise Foo, "#{fetch { raise Bar, 'bad' }}"
      RUBY
    end

    it 'accepts a raise when exception object is assigned to a local variable' do
      expect_no_offenses('raise error_class, msg')
    end

    it 'accepts a raise with msg argument' do
      expect_no_offenses('raise msg')
    end

    it 'accepts a raise with `new` method without receiver' do
      expect_no_offenses('raise new')
    end
  end
end
