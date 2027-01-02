# frozen_string_literal: true

RSpec.describe RuboCop::Cop::Naming::RescuedExceptionsVariableName, :config do
  context 'with default config' do
    context 'with explicit rescue' do
      context 'with `Exception` variable' do
        it 'registers an offense when using `exc`' do
          expect_offense(<<~RUBY)
            begin
              something
            rescue MyException => exc
                                  ^^^ Use `e` instead of `exc`.
              # do something
            end
          RUBY

          expect_correction(<<~RUBY)
            begin
              something
            rescue MyException => e
              # do something
            end
          RUBY
        end

        it 'registers an offense when using `_exc`' do
          expect_offense(<<~RUBY)
            begin
              something
            rescue MyException => _exc
                                  ^^^^ Use `_e` instead of `_exc`.
              # do something
            end
          RUBY

          expect_correction(<<~RUBY)
            begin
              something
            rescue MyException => _e
              # do something
            end
          RUBY
        end

        it 'registers an offense when using `exc` and renames its usage' do
          expect_offense(<<~RUBY)
            begin
              something
            rescue MyException => exc
                                  ^^^ Use `e` instead of `exc`.
              exc
            end
          RUBY

          expect_correction(<<~RUBY)
            begin
              something
            rescue MyException => e
              e
            end
          RUBY
        end

        it 'registers offenses when using `foo` and `bar` in multiple rescues' do
          expect_offense(<<~RUBY)
            begin
              something
            rescue FooException => foo
                                   ^^^ Use `e` instead of `foo`.
              # do something
            rescue BarException => bar
                                   ^^^ Use `e` instead of `bar`.
              # do something
            end
          RUBY

          expect_correction(<<~RUBY)
            begin
              something
            rescue FooException => e
              # do something
            rescue BarException => e
              # do something
            end
          RUBY
        end

        it 'registers an offense when using `error` for an explicit hash value' do
          expect_offense(<<~RUBY)
            begin
            rescue => error
                      ^^^^^ Use `e` instead of `error`.
              do_something(error: error)
            end
          RUBY

          expect_correction(<<~RUBY)
            begin
            rescue => e
              do_something(error: e)
            end
          RUBY
        end

        it 'registers an offense when using `error` for an omitted hash value', :ruby31 do
          expect_offense(<<~RUBY)
            begin
            rescue => error
                      ^^^^^ Use `e` instead of `error`.
              do_something(error:)
            end
          RUBY

          expect_correction(<<~RUBY)
            begin
            rescue => e
              do_something(error: e)
            end
          RUBY
        end

        it 'does not register an offense when using `e`' do
          expect_no_offenses(<<~RUBY)
            begin
              something
            rescue MyException => e
              # do something
            end
          RUBY
        end

        it 'does not register an offense when using `_e`' do
          expect_no_offenses(<<~RUBY)
            begin
              something
            rescue MyException => _e
              # do something
            end
          RUBY
        end

        it 'does not register an offense when using _e followed by e' do
          expect_no_offenses(<<~RUBY)
            begin
              something
            rescue MyException => _e
              # do something
            rescue AnotherException => e
              # do something
            end
          RUBY
        end
      end

      context 'without `Exception` variable' do
        it 'does not register an offense' do
          expect_no_offenses(<<~RUBY)
            begin
              something
            rescue MyException
              # do something
            end
          RUBY
        end
      end

      context 'shadowing an external variable' do
        it 'does not register an offense' do
          expect_no_offenses(<<~RUBY)
            e = 'error message'
            begin
              something
            rescue StandardError => e1
              log(e, e1)
            end
          RUBY
        end
      end

      context 'with lower letters class name' do
        it 'does not register an offense' do
          expect_no_offenses(<<~RUBY)
            begin
              something
            rescue my_exception
              # do something
            end
          RUBY
        end
      end

      context 'with method as `Exception`' do
        it 'does not register an offense without variable name' do
          expect_no_offenses(<<~RUBY)
            begin
              something
            rescue ActiveSupport::JSON.my_method
              # do something
            end
          RUBY
        end

        it 'does not register an offense with expected variable name' do
          expect_no_offenses(<<~RUBY)
            begin
              something
            rescue ActiveSupport::JSON.my_method => e
              # do something
            end
          RUBY
        end

        it 'registers an offense with unexpected variable name' do
          expect_offense(<<~RUBY)
            begin
              something
            rescue ActiveSupport::JSON.my_method => exc
                                                    ^^^ Use `e` instead of `exc`.
              # do something
            end
          RUBY

          expect_correction(<<~RUBY)
            begin
              something
            rescue ActiveSupport::JSON.my_method => e
              # do something
            end
          RUBY
        end
      end

      context 'with splat operator as `Exception` list' do
        it 'does not register an offense without variable name' do
          expect_no_offenses(<<~RUBY)
            begin
              something
            rescue *handled
              # do something
            end
          RUBY
        end

        it 'does not register an offense with expected variable name' do
          expect_no_offenses(<<~RUBY)
            begin
              something
            rescue *handled => e
              # do something
            end
          RUBY
        end

        it 'registers an offense with unexpected variable name' do
          expect_offense(<<~RUBY)
            begin
              something
            rescue *handled => exc
                               ^^^ Use `e` instead of `exc`.
              # do something
            end
          RUBY

          expect_correction(<<~RUBY)
            begin
              something
            rescue *handled => e
              # do something
            end
          RUBY
        end
      end
    end

    context 'with implicit rescue' do
      context 'with `Exception` variable' do
        it 'registers an offense when using `exc`' do
          expect_offense(<<~RUBY)
            begin
              something
            rescue => exc
                      ^^^ Use `e` instead of `exc`.
              # do something
            end
          RUBY

          expect_correction(<<~RUBY)
            begin
              something
            rescue => e
              # do something
            end
          RUBY
        end

        it 'registers an offense when using `_exc`' do
          expect_offense(<<~RUBY)
            begin
              something
            rescue => _exc
                      ^^^^ Use `_e` instead of `_exc`.
              # do something
            end
          RUBY

          expect_correction(<<~RUBY)
            begin
              something
            rescue => _e
              # do something
            end
          RUBY
        end

        it 'does not register an offense when using `e`' do
          expect_no_offenses(<<~RUBY)
            begin
              something
            rescue => e
              # do something
            end
          RUBY
        end

        it 'does not register an offense when using `_e`' do
          expect_no_offenses(<<~RUBY)
            begin
              something
            rescue => _e
              # do something
            end
          RUBY
        end
      end

      context 'without `Exception` variable' do
        it 'does not register an offense' do
          expect_no_offenses(<<~RUBY)
            begin
              something
            rescue
              # do something
            end
          RUBY
        end
      end
    end

    context 'with variable being referenced' do
      it 'renames the variable references when autocorrecting' do
        expect_offense(<<~RUBY)
          begin
            get something
          rescue ActiveResource::Redirection => redirection
                                                ^^^^^^^^^^^ Use `e` instead of `redirection`.
            redirect_to redirection.response['Location']
          end
        RUBY

        expect_correction(<<~RUBY)
          begin
            get something
          rescue ActiveResource::Redirection => e
            redirect_to e.response['Location']
          end
        RUBY
      end
    end

    context 'when the variable is reassigned' do
      it 'only corrects uses of the exception' do
        expect_offense(<<~RUBY)
          def main
            raise
          rescue StandardError => error
                                  ^^^^^ Use `e` instead of `error`.
            error = {
              error_message: error.message
            }
            puts error
          end
        RUBY

        expect_correction(<<~RUBY)
          def main
            raise
          rescue StandardError => e
            error = {
              error_message: e.message
            }
            puts error
          end
        RUBY
      end

      it 'only corrects the exception variable' do
        expect_offense(<<~RUBY)
          def main
            raise
          rescue StandardError => error
                                  ^^^^^ Use `e` instead of `error`.
            message = error.message
            puts message
          end
        RUBY

        expect_correction(<<~RUBY)
          def main
            raise
          rescue StandardError => e
            message = e.message
            puts message
          end
        RUBY
      end

      it 'corrects only up to the reassignment, leaving later references untouched' do
        expect_offense(<<~RUBY)
          begin
            do_something
          rescue StandardError => error
                                  ^^^^^ Use `e` instead of `error`.
            error = build_message(error)
          end
          puts error
        RUBY

        expect_correction(<<~RUBY)
          begin
            do_something
          rescue StandardError => e
            error = build_message(e)
          end
          puts error
        RUBY
      end
    end

    context 'when the variable is reassigned using multiple assignment' do
      it 'only corrects uses of the exception' do
        expect_offense(<<~RUBY)
          def main
            raise
          rescue StandardError => error
                                  ^^^^^ Use `e` instead of `error`.
            error, foo = 1, error
            puts error
          end
        RUBY

        expect_correction(<<~RUBY)
          def main
            raise
          rescue StandardError => e
            error, foo = 1, e
            puts error
          end
        RUBY
      end
    end

    context 'with multiple branches' do
      it 'registers and corrects each offense' do
        expect_offense(<<~RUBY)
          begin
            something
          rescue MyException => exc
                                ^^^ Use `e` instead of `exc`.
            # do something
          rescue OtherException => exc
                                   ^^^ Use `e` instead of `exc`.
            # do something else
          end
        RUBY

        expect_correction(<<~RUBY)
          begin
            something
          rescue MyException => e
            # do something
          rescue OtherException => e
            # do something else
          end
        RUBY
      end
    end

    context 'with nested rescues' do
      it 'handles it' do
        expect_offense(<<~RUBY)
          begin
          rescue StandardError => e1
                                  ^^ Use `e` instead of `e1`.
            begin
              log(e1)
            rescue StandardError => e2
              log(e1, e2)
            end
          end
        RUBY

        expect_correction(<<~RUBY)
          begin
          rescue StandardError => e
            begin
              log(e)
            rescue StandardError => e2
              log(e, e2)
            end
          end
        RUBY
      end
    end

    context 'when the variable is referenced after `rescue` statement' do
      it 'handles it' do
        expect_offense(<<~RUBY)
          begin
            something
          rescue StandardError => e1
                                  ^^ Use `e` instead of `e1`.
          end
          foo(e1)
        RUBY

        expect_correction(<<~RUBY)
          begin
            something
          rescue StandardError => e
          end
          foo(e)
        RUBY
      end

      it 'registers an offense but does not correct when a method is called on `begin`' do
        expect_offense(<<~RUBY)
          begin
            something
          rescue StandardError => e1
                                  ^^ Use `e` instead of `e1`.
          end.foo
        RUBY

        expect_no_corrections
      end

      it 'registers an offense but does not correct when a method with a block referencing the variable is called on `begin`' do
        expect_offense(<<~RUBY)
          begin
            something
          rescue StandardError => e1
                                  ^^ Use `e` instead of `e1`.
          end.foo { e1 }
        RUBY

        expect_no_corrections
      end

      it 'registers an offense but does not correct when a method chain referencing the variable is called on `begin`' do
        expect_offense(<<~RUBY)
          begin
            something
          rescue StandardError => e1
                                  ^^ Use `e` instead of `e1`.
          end.foo.bar(e1)
        RUBY

        expect_no_corrections
      end

      it 'registers an offense but does not correct when a method is called on `begin` and the variable is referenced afterwards' do
        expect_offense(<<~RUBY)
          begin
            something
          rescue StandardError => e1
                                  ^^ Use `e` instead of `e1`.
          end.foo
          bar(e1)
        RUBY

        expect_no_corrections
      end

      it 'registers an offense but does not correct when a method is safe-navigation called on `begin`' do
        expect_offense(<<~RUBY)
          begin
            something
          rescue StandardError => e1
                                  ^^ Use `e` instead of `e1`.
          end&.foo(e1)
        RUBY

        expect_no_corrections
      end

      it 'registers an offense and corrects when `begin` is the scope of a constant' do
        expect_offense(<<~RUBY)
          begin
            something
          rescue StandardError => e1
                                  ^^ Use `e` instead of `e1`.
          end::Foo = e1
        RUBY

        expect_correction(<<~RUBY)
          begin
            something
          rescue StandardError => e
          end::Foo = e
        RUBY
      end
    end

    context 'when the variable is referenced outside of the `rescue` clause' do
      it 'corrects the reference in `ensure`' do
        expect_offense(<<~RUBY)
          def call(env)
            @app.call(env)
          rescue StandardError => error
                                  ^^^^^ Use `e` instead of `error`.
            raise
          ensure
            instrument(error)
          end
        RUBY

        expect_correction(<<~RUBY)
          def call(env)
            @app.call(env)
          rescue StandardError => e
            raise
          ensure
            instrument(e)
          end
        RUBY
      end

      it 'corrects only up to the reassignment in `rescue`, leaving the reference in `ensure` untouched' do
        expect_offense(<<~RUBY)
          begin
            something
          rescue StandardError => error
                                  ^^^^^ Use `e` instead of `error`.
            error = wrap(error)
            raise error
          ensure
            log(error)
          end
        RUBY

        expect_correction(<<~RUBY)
          begin
            something
          rescue StandardError => e
            error = wrap(e)
            raise error
          ensure
            log(error)
          end
        RUBY
      end

      it 'corrects the reference after `rescue` clauses which use the same variable' do
        expect_offense(<<~RUBY)
          begin
            something
          rescue ArgumentError => error
                                  ^^^^^ Use `e` instead of `error`.
            log(error)
          rescue StandardError => error
                                  ^^^^^ Use `e` instead of `error`.
            raise
          else
            log(error)
          ensure
            log(error)
          end
        RUBY

        expect_correction(<<~RUBY)
          begin
            something
          rescue ArgumentError => e
            log(e)
          rescue StandardError => e
            raise
          else
            log(e)
          ensure
            log(e)
          end
        RUBY
      end

      it 'corrects the reference after an assignment of the `begin` value' do
        expect_offense(<<~RUBY)
          response = begin
            something
          rescue StandardError => error
                                  ^^^^^ Use `e` instead of `error`.
            nil
          end
          log(error) if error
        RUBY

        expect_correction(<<~RUBY)
          response = begin
            something
          rescue StandardError => e
            nil
          end
          log(e) if e
        RUBY
      end

      it 'corrects the reference after a conditional which contains `begin`' do
        expect_offense(<<~RUBY)
          if foo?
            begin
              something
            rescue StandardError => error
                                    ^^^^^ Use `e` instead of `error`.
            end
          end
          log(error)
        RUBY

        expect_correction(<<~RUBY)
          if foo?
            begin
              something
            rescue StandardError => e
            end
          end
          log(e)
        RUBY
      end

      it 'corrects only the exception, leaving a block parameter with the same name untouched' do
        expect_offense(<<~RUBY)
          begin
            something
          rescue StandardError => error
                                  ^^^^^ Use `e` instead of `error`.
            log(error)
          end
          errors.each { |error| log(error) }
        RUBY

        expect_correction(<<~RUBY)
          begin
            something
          rescue StandardError => e
            log(e)
          end
          errors.each { |error| log(error) }
        RUBY
      end

      it 'registers an offense but does not correct when the variable is assigned outside of a block' do
        expect_offense(<<~RUBY)
          error = nil
          thread = Thread.new do
            something
          rescue StandardError => error
                                  ^^^^^ Use `e` instead of `error`.
            log(error)
          end
          thread.join
          raise error if error
        RUBY

        expect_no_corrections
      end

      it 'registers an offense but does not correct when another `begin` assigns the variable' do
        expect_offense(<<~RUBY)
          begin
            something
          rescue StandardError => error
                                  ^^^^^ Use `e` instead of `error`.
          end
          begin
            something_else
          rescue StandardError => error
                                  ^^^^^ Use `e` instead of `error`.
          end
          log(error)
        RUBY

        expect_no_corrections
      end

      it 'registers an offense but does not correct when the variable is referenced before `begin`' do
        expect_offense(<<~RUBY)
          last_error = nil
          loop do
            raise last_error if last_error && attempts > 3

            begin
              something
            rescue StandardError => last_error
                                    ^^^^^^^^^^ Use `e` instead of `last_error`.
              attempts += 1
            end
          end
        RUBY

        expect_no_corrections
      end
    end

    context 'when the preferred name belongs to another variable' do
      it 'registers an offense but does not correct when a block parameter hides it' do
        expect_offense(<<~RUBY)
          begin
            something
          rescue StandardError => error
                                  ^^^^^ Use `e` instead of `error`.
            nil
          ensure
            items.each { |e| log(e, error) }
          end
        RUBY

        expect_no_corrections
      end

      it 'registers an offense but does not correct when it is assigned after `begin`' do
        expect_offense(<<~RUBY)
          begin
            something
          rescue StandardError => error
                                  ^^^^^ Use `e` instead of `error`.
            nil
          end
          e = 5
          log(e, error)
        RUBY

        expect_no_corrections
      end

      it 'registers an offense but does not correct when it is assigned before `begin`' do
        expect_offense(<<~RUBY)
          e = 5
          begin
            something
          rescue StandardError => error
                                  ^^^^^ Use `e` instead of `error`.
            nil
          end
          log(e)
        RUBY

        expect_no_corrections
      end

      it 'registers an offense but does not correct when the exception of another `rescue` is used afterwards' do
        expect_offense(<<~RUBY)
          begin
            something
          rescue ArgumentError => e
            nil
          rescue StandardError => error
                                  ^^^^^ Use `e` instead of `error`.
            log(error)
          end
          raise e if e
        RUBY

        expect_no_corrections
      end

      it 'registers offenses but does not correct when two exceptions are used afterwards' do
        expect_offense(<<~RUBY)
          begin
            something
          rescue ArgumentError => foo
                                  ^^^ Use `e` instead of `foo`.
            nil
          rescue StandardError => bar
                                  ^^^ Use `e` instead of `bar`.
            nil
          ensure
            log(foo, bar)
          end
        RUBY

        expect_no_corrections
      end

      it 'registers an offense and corrects when it is only used in another `rescue`' do
        expect_offense(<<~RUBY)
          begin
            something
          rescue ArgumentError => e
            log(e)
          rescue StandardError => error
                                  ^^^^^ Use `e` instead of `error`.
            raise
          ensure
            log(error)
          end
        RUBY

        expect_correction(<<~RUBY)
          begin
            something
          rescue ArgumentError => e
            log(e)
          rescue StandardError => e
            raise
          ensure
            log(e)
          end
        RUBY
      end
    end

    context 'when the variable is reassigned in a loop' do
      it 'registers an offense but does not correct for a block' do
        expect_offense(<<~RUBY)
          begin
            something
          rescue StandardError => error
                                  ^^^^^ Use `e` instead of `error`.
            2.times do
              out << error.to_s
              error = 'changed'
            end
          end
        RUBY

        expect_no_corrections
      end

      %w[while until].each do |keyword|
        it "registers an offense but does not correct for `#{keyword}`" do
          expect_offense(<<~RUBY)
            begin
              something
            rescue StandardError => error
                                    ^^^^^ Use `e` instead of `error`.
              #{keyword} foo?
                log(error)
                error = nil
              end
            end
          RUBY

          expect_no_corrections
        end
      end

      it 'registers an offense but does not correct when the loop contains `begin`' do
        expect_offense(<<~RUBY)
          while foo?
            begin
              something
            rescue StandardError => error
                                    ^^^^^ Use `e` instead of `error`.
              nil
            end
            break unless error
            error = nil
          end
        RUBY

        expect_no_corrections
      end

      it 'registers an offense and corrects when the variable belongs to the block' do
        expect_offense(<<~RUBY)
          items.each do |item|
            something(item)
          rescue StandardError => error
                                  ^^^^^ Use `e` instead of `error`.
            error = wrap(error)
            raise error
          end
        RUBY

        expect_correction(<<~RUBY)
          items.each do |item|
            something(item)
          rescue StandardError => e
            error = wrap(e)
            raise error
          end
        RUBY
      end
    end

    context 'when the variable is conditionally reassigned' do
      it 'registers an offense but does not correct when the variable is referenced afterwards' do
        expect_offense(<<~RUBY)
          begin
            something
          rescue StandardError => error
                                  ^^^^^ Use `e` instead of `error`.
            error = wrap(error) unless error.is_a?(Error)
            raise error
          end
        RUBY

        expect_no_corrections
      end

      it 'registers an offense but does not correct when a nested `rescue` uses the same variable' do
        expect_offense(<<~RUBY)
          begin
            something
          rescue StandardError => error
                                  ^^^^^ Use `e` instead of `error`.
            begin
              cleanup
            rescue StandardError => error
              log(error)
            end
            raise error
          end
        RUBY

        expect_no_corrections
      end

      it 'registers an offense and corrects when the variable is not referenced afterwards' do
        expect_offense(<<~RUBY)
          begin
            something
          rescue StandardError => error
                                  ^^^^^ Use `e` instead of `error`.
            log(error)
            error = nil if foo?
          end
        RUBY

        expect_correction(<<~RUBY)
          begin
            something
          rescue StandardError => e
            log(e)
            error = nil if foo?
          end
        RUBY
      end
    end

    context 'when exception is assigned with writer method' do
      it 'does not register an offense' do
        expect_no_offenses(<<~RUBY)
          begin
            something
          rescue => storage.exception
            # do something
          end
        RUBY
      end
    end

    context 'when the exception is not assigned to a local variable' do
      it 'does not register an offense for an instance variable' do
        expect_no_offenses(<<~RUBY)
          def run
            something
          rescue StandardError => @error
            log(@error)
          end
        RUBY
      end

      it 'does not register an offense for a class variable' do
        expect_no_offenses(<<~RUBY)
          begin
            something
          rescue StandardError => @@error
            # do something
          end
        RUBY
      end

      it 'does not register an offense for a global variable' do
        expect_no_offenses(<<~RUBY)
          begin
            something
          rescue StandardError => $error
            # do something
          end
        RUBY
      end

      it 'does not register an offense for a constant' do
        expect_no_offenses(<<~RUBY)
          begin
            something
          rescue StandardError => ERROR
            # do something
          end
        RUBY
      end
    end
  end

  context 'with the `PreferredName` setup' do
    let(:cop_config) { { 'PreferredName' => 'exception' } }

    it 'registers an offense when using `e`' do
      expect_offense(<<~RUBY)
        begin
          something
        rescue MyException => e
                              ^ Use `exception` instead of `e`.
          # do something
        end
      RUBY

      expect_correction(<<~RUBY)
        begin
          something
        rescue MyException => exception
          # do something
        end
      RUBY
    end

    it 'registers an offense when using `_e`' do
      expect_offense(<<~RUBY)
        begin
          something
        rescue MyException => _e
                              ^^ Use `_exception` instead of `_e`.
          # do something
        end
      RUBY

      expect_correction(<<~RUBY)
        begin
          something
        rescue MyException => _exception
          # do something
        end
      RUBY
    end

    it 'registers offenses when using `foo` and `bar` in multiple rescues' do
      expect_offense(<<~RUBY)
        begin
          something
        rescue FooException => foo
                               ^^^ Use `exception` instead of `foo`.
          # do something
        rescue BarException => bar
                               ^^^ Use `exception` instead of `bar`.
          # do something
        end
      RUBY

      expect_correction(<<~RUBY)
        begin
          something
        rescue FooException => exception
          # do something
        rescue BarException => exception
          # do something
        end
      RUBY
    end

    it 'does not register an offense when using `exception`' do
      expect_no_offenses(<<~RUBY)
        begin
          something
        rescue MyException => exception
          # do something
        end
      RUBY
    end

    it 'does not register an offense when using `_exception`' do
      expect_no_offenses(<<~RUBY)
        begin
          something
        rescue MyException => _exception
          # do something
        end
      RUBY
    end
  end
end
