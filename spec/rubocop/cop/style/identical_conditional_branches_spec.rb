# frozen_string_literal: true

RSpec.describe RuboCop::Cop::Style::IdenticalConditionalBranches, :config do
  it 'does not move the declaration of the local read by the case condition', :ruby30 do
    expect_offense(<<~RUBY)
      x = case x
      in foo then do_foo
                  ^^^^^^ Move `do_foo` out of the conditional.
      else do_foo
           ^^^^^^ Move `do_foo` out of the conditional.
      end
    RUBY

    expect_no_corrections
  end

  context 'on if..else with identical bodies' do
    it 'registers and corrects an offense' do
      expect_offense(<<~RUBY)
        if something
          do_x
          ^^^^ Move `do_x` out of the conditional.
        else
          do_x
          ^^^^ Move `do_x` out of the conditional.
        end
      RUBY

      expect_correction(<<~RUBY)
        if something
        else
        end
        do_x
      RUBY
    end
  end

  context 'when the conditional is nested inside a method' do
    it 'hoists the trailing expression with the surrounding indentation' do
      expect_offense(<<~RUBY)
        def foo
          if something
            bar
            do_x
            ^^^^ Move `do_x` out of the conditional.
          else
            baz
            do_x
            ^^^^ Move `do_x` out of the conditional.
          end
        end
      RUBY

      expect_correction(<<~RUBY)
        def foo
          if something
            bar
          else
            baz
          end
          do_x
        end
      RUBY
    end
  end

  context 'on if..else with identical trailing lines' do
    it 'registers and corrects an offense' do
      expect_offense(<<~RUBY)
        if something
          method_call_here(1, 2, 3)
          do_x
          ^^^^ Move `do_x` out of the conditional.
        else
          1 + 2 + 3
          do_x
          ^^^^ Move `do_x` out of the conditional.
        end
      RUBY

      expect_correction(<<~RUBY)
        if something
          method_call_here(1, 2, 3)
        else
          1 + 2 + 3
        end
        do_x
      RUBY
    end
  end

  context 'on if..else with identical leading lines' do
    it 'registers and corrects an offense' do
      expect_offense(<<~RUBY)
        if something
          do_x
          ^^^^ Move `do_x` out of the conditional.
          method_call_here(1, 2, 3)
        else
          do_x
          ^^^^ Move `do_x` out of the conditional.
          1 + 2 + 3
        end
      RUBY

      expect_correction(<<~RUBY)
        do_x
        if something
          method_call_here(1, 2, 3)
        else
          1 + 2 + 3
        end
      RUBY
    end
  end

  context 'on if..else with identical trailing lines and the else branch on one line' do
    it 'registers and corrects an offense' do
      expect_offense(<<~RUBY)
        if something
          method_call_here(1, 2, 3)
          do_x
          ^^^^ Move `do_x` out of the conditional.
        else; do_x; end
              ^^^^ Move `do_x` out of the conditional.
      RUBY

      expect_correction(<<~RUBY)
        if something
          method_call_here(1, 2, 3)
        else; end
        do_x
      RUBY
    end
  end

  context 'on if..else with identical trailing expressions after other expressions on the same line' do
    it 'registers and corrects an offense' do
      expect_offense(<<~RUBY)
        if something
          method_call_here(1, 2, 3); do_x
                                     ^^^^ Move `do_x` out of the conditional.
        else
          1 + 2 + 3; do_x
                     ^^^^ Move `do_x` out of the conditional.
        end
      RUBY

      expect_correction(<<~RUBY)
        if something
          method_call_here(1, 2, 3)
        else
          1 + 2 + 3
        end
        do_x
      RUBY
    end
  end

  context 'on if..else with identical leading expressions before other expressions on the same line' do
    it 'registers and corrects an offense' do
      expect_offense(<<~RUBY)
        if something
          do_x; method_call_here(1, 2, 3)
          ^^^^ Move `do_x` out of the conditional.
        else
          do_x; 1 + 2 + 3
          ^^^^ Move `do_x` out of the conditional.
        end
      RUBY

      expect_correction(<<~RUBY)
        do_x
        if something
          method_call_here(1, 2, 3)
        else
          1 + 2 + 3
        end
      RUBY
    end
  end

  context 'on if..else with identical trailing lines and a trailing comment' do
    it 'registers and corrects an offense keeping the comment' do
      expect_offense(<<~RUBY)
        if something
          method_call_here(1, 2, 3)
          do_x # comment
          ^^^^ Move `do_x` out of the conditional.
        else
          1 + 2 + 3
          do_x
          ^^^^ Move `do_x` out of the conditional.
        end
      RUBY

      expect_correction(<<~RUBY)
        if something
          method_call_here(1, 2, 3)
          # comment
        else
          1 + 2 + 3
        end
        do_x
      RUBY
    end
  end

  context 'on if...else with identical leading lines and using index assign' do
    it 'registers and corrects an offense' do
      expect_offense(<<~RUBY)
        if condition
          h[:key] = foo
          ^^^^^^^^^^^^^ Move `h[:key] = foo` out of the conditional.
          bar
        else
          h[:key] = foo
          ^^^^^^^^^^^^^ Move `h[:key] = foo` out of the conditional.
          baz
        end
      RUBY

      expect_correction(<<~RUBY)
        h[:key] = foo
        if condition
          bar
        else
          baz
        end
      RUBY
    end
  end

  context 'on if...else with identical leading lines and index assign to condition value' do
    it 'does not register an offense' do
      expect_no_offenses(<<~RUBY)
        if h[:key]
          h[:key] = foo
          bar
        else
          h[:key] = foo
          baz
        end
      RUBY
    end
  end

  context 'on if...else with identical leading lines and assign to `self.foo`' do
    it 'registers and corrects an offense' do
      expect_offense(<<~RUBY)
        if something
          self.foo ||= default
          ^^^^^^^^^^^^^^^^^^^^ Move `self.foo ||= default` out of the conditional.
          do_x
        else
          self.foo ||= default
          ^^^^^^^^^^^^^^^^^^^^ Move `self.foo ||= default` out of the conditional.
          do_y
        end
      RUBY

      expect_correction(<<~RUBY)
        self.foo ||= default
        if something
          do_x
        else
          do_y
        end
      RUBY
    end
  end

  context 'on if..else with identical leading lines and assign to condition value of method call receiver' do
    it "doesn't register an offense" do
      expect_no_offenses(<<~RUBY)
        if x.condition
          x = do_something
          foo
        else
          x = do_something
          bar
        end
      RUBY
    end
  end

  context 'on if..else with identical leading lines and assign to condition value of safe navigation call receiver' do
    it "doesn't register an offense" do
      expect_no_offenses(<<~RUBY)
        if x&.condition
          x = do_something
          foo
        else
          x = do_something
          bar
        end
      RUBY
    end
  end

  context 'on if..else with identical leading lines and assign to condition value of method call' do
    it "doesn't register an offense" do
      expect_no_offenses(<<~RUBY)
        if x
          x = do_something
          foo
        else
          x = do_something
          bar
        end
      RUBY
    end
  end

  context 'on if..else with identical leading lines and assign to condition local variable' do
    it "doesn't register an offense" do
      expect_no_offenses(<<~RUBY)
        x = 42

        if x
          x = do_something
          foo
        else
          x = do_something
          bar
        end
      RUBY
    end
  end

  context 'on if..else with identical leading lines and assign to condition instance variable' do
    it "doesn't register an offense" do
      expect_no_offenses(<<~RUBY)
        if @x
          @x = do_something
          foo
        else
          @x = do_something
          bar
        end
      RUBY
    end
  end

  context 'on if..else with identical trailing lines and assign to condition value' do
    it 'registers and corrects an offense' do
      expect_offense(<<~RUBY)
        if x.condition
          foo
          x = do_something
          ^^^^^^^^^^^^^^^^ Move `x = do_something` out of the conditional.
        else
          bar
          x = do_something
          ^^^^^^^^^^^^^^^^ Move `x = do_something` out of the conditional.
        end
      RUBY

      expect_correction(<<~RUBY)
        if x.condition
          foo
        else
          bar
        end
        x = do_something
      RUBY
    end
  end

  context 'on if..else with identical leading lines, single child branch and last node of the parent' do
    it "doesn't register an offense" do
      expect_no_offenses(<<~RUBY)
        def foo
          if something
            do_x
          else
            do_x
            1 + 2 + 3
          end
        end

        def bar
          y = if something
                do_x
              else
                do_x
                1 + 2 + 3
              end
          do_something_else
        end
      RUBY
    end
  end

  context 'on if..elsif with no else' do
    it "doesn't register an offense" do
      expect_no_offenses(<<~RUBY)
        if something
          do_x
        elsif something_else
          do_x
        end
      RUBY
    end
  end

  context 'on if..else with slightly different trailing lines' do
    it "doesn't register an offense" do
      expect_no_offenses(<<~RUBY)
        if something
          do_x(1)
        else
          do_x(2)
        end
      RUBY
    end
  end

  context 'on if..else with identical bodies and assigning to a variable used in `if` condition' do
    it "doesn't register an offense" do
      expect_no_offenses(<<~RUBY)
        x = 0
        if x == 0
          x += 1
          foo
        else
          x += 1
          bar
        end
      RUBY
    end
  end

  context 'on case with identical bodies' do
    it 'registers an offense and corrects' do
      expect_offense(<<~RUBY)
        case something
        when :a
          do_x
          ^^^^ Move `do_x` out of the conditional.
        when :b
          do_x
          ^^^^ Move `do_x` out of the conditional.
        else
          do_x
          ^^^^ Move `do_x` out of the conditional.
        end
      RUBY

      expect_correction(<<~RUBY)
        case something
        when :a
        when :b
        else
        end
        do_x
      RUBY
    end
  end

  # Regression: https://github.com/rubocop/rubocop/issues/3868
  context 'when one of the case branches is empty' do
    it 'does not register an offense' do
      expect_no_offenses(<<~RUBY)
        case value
        when cond1
        else
          if cond2
          else
          end
        end
      RUBY
    end
  end

  context 'on case with identical trailing lines' do
    it 'registers and corrects an offense' do
      expect_offense(<<~RUBY)
        case something
        when :a
          x1
          do_x
          ^^^^ Move `do_x` out of the conditional.
        when :b
          x2
          do_x
          ^^^^ Move `do_x` out of the conditional.
        else
          x3
          do_x
          ^^^^ Move `do_x` out of the conditional.
        end
      RUBY

      expect_correction(<<~RUBY)
        case something
        when :a
          x1
        when :b
          x2
        else
          x3
        end
        do_x
      RUBY
    end
  end

  context 'on case with identical leading lines' do
    it 'registers and corrects an offense' do
      expect_offense(<<~RUBY)
        case something
        when :a
          do_x
          ^^^^ Move `do_x` out of the conditional.
          x1
        when :b
          do_x
          ^^^^ Move `do_x` out of the conditional.
          x2
        else
          do_x
          ^^^^ Move `do_x` out of the conditional.
          x3
        end
      RUBY

      expect_correction(<<~RUBY)
        do_x
        case something
        when :a
          x1
        when :b
          x2
        else
          x3
        end
      RUBY
    end
  end

  context 'on case with identical leading lines when handling nil case branches' do
    it 'registers and corrects an offense' do
      expect_no_offenses(<<~RUBY)
        case something
        when :a
          nil
        when :b
          do_x
          x1
        else
          do_x
          x2
        end
      RUBY
    end
  end

  context 'on case with identical leading lines when handling empty case branches' do
    it 'registers and corrects an offense' do
      expect_no_offenses(<<~RUBY)
        case something
        when :a
          ()
        when :b
          do_x
          x1
        else
          do_x
          x2
        end
      RUBY
    end
  end

  context 'on case with identical leading lines, single child branch and last node of the parent' do
    it "doesn't register an offense" do
      expect_no_offenses(<<~RUBY)
        def foo
          case something
          when :a
            do_x
          when :b
            do_x
            x2
          else
            do_x
            x3
          end
        end

        def bar
          x = case something
              when :a
                do_x
              when :b
                do_x
                x2
              else
                do_x
                x3
              end
          do_something
        end
      RUBY
    end
  end

  context 'on case without else' do
    it "doesn't register an offense" do
      expect_no_offenses(<<~RUBY)
        case something
        when :a
          do_x
        when :b
          do_x
        end
      RUBY
    end
  end

  context 'on case with empty when' do
    it "doesn't register an offense" do
      expect_no_offenses(<<~RUBY)
        case something
        when :a
          do_x
          do_y
        when :b
        else
          do_x
          do_z
        end
      RUBY
    end
  end

  context 'on case..when with identical bodies and assigning to a variable used in `case` condition' do
    it "doesn't register an offense" do
      expect_no_offenses(<<~RUBY)
        x = 0
        case x
        when 1
          x += 1
          foo
        when 42
          x += 1
          bar
        end
      RUBY
    end
  end

  context 'when using pattern matching', :ruby27 do
    context 'on case-match with identical bodies' do
      it 'registers an offense and corrects' do
        expect_offense(<<~RUBY)
          case something
          in :a
            do_x
            ^^^^ Move `do_x` out of the conditional.
          in :b
            do_x
            ^^^^ Move `do_x` out of the conditional.
          else
            do_x
            ^^^^ Move `do_x` out of the conditional.
          end
        RUBY

        expect_correction(<<~RUBY)
          case something
          in :a
          in :b
          else
          end
          do_x
        RUBY
      end

      context 'on case..in with identical bodies and assigning to a variable used in `case` condition' do
        it "doesn't register an offense" do
          expect_no_offenses(<<~RUBY)
            x = 0
            case x
            in 1
              x += 1
              foo
            in 42
              x += 1
              bar
            end
          RUBY
        end
      end
    end

    context 'when one of the case-match branches is empty' do
      it 'does not register an offense' do
        expect_no_offenses(<<~RUBY)
          case value
          in cond1
          else
            if cond2
            else
            end
          end
        RUBY
      end
    end

    context 'on case-match with identical trailing lines' do
      it 'registers and corrects an offense' do
        expect_offense(<<~RUBY)
          case something
          in :a
            x1
            do_x
            ^^^^ Move `do_x` out of the conditional.
          in :b
            x2
            do_x
            ^^^^ Move `do_x` out of the conditional.
          else
            x3
            do_x
            ^^^^ Move `do_x` out of the conditional.
          end
        RUBY

        expect_correction(<<~RUBY)
          case something
          in :a
            x1
          in :b
            x2
          else
            x3
          end
          do_x
        RUBY
      end
    end

    context 'on case-match with identical leading lines' do
      it 'registers and corrects an offense' do
        expect_offense(<<~RUBY)
          case something
          in :a
            do_x
            ^^^^ Move `do_x` out of the conditional.
            x1
          in :b
            do_x
            ^^^^ Move `do_x` out of the conditional.
            x2
          else
            do_x
            ^^^^ Move `do_x` out of the conditional.
            x3
          end
        RUBY

        expect_correction(<<~RUBY)
          do_x
          case something
          in :a
            x1
          in :b
            x2
          else
            x3
          end
        RUBY
      end
    end

    context 'on case-match with identical leading lines, single child branch and last node of the parent' do
      it "doesn't register an offense" do
        expect_no_offenses(<<~RUBY)
          def foo
            case something
            in :a
              do_x
            in :b
              do_x
              x2
            else
              do_x
              x3
            end
          end

          def bar
            y = case something
                in :a
                  do_x
                in :b
                  do_x
                  x2
                else
                  do_x
                  x3
                end
            do_something
          end
        RUBY
      end
    end

    context 'on case-match without else' do
      it "doesn't register an offense" do
        expect_no_offenses(<<~RUBY)
          case something
          in :a
            do_x
          in :b
            do_x
          end
        RUBY
      end
    end

    context 'on case-match with empty when' do
      it "doesn't register an offense" do
        expect_no_offenses(<<~RUBY)
          case something
          in :a
            do_x
            do_y
          in :b
          else
            do_x
            do_z
          end
        RUBY
      end
    end
  end

  context 'when the conditional is used as a method argument' do
    it 'registers an offense but does not correct' do
      expect_offense(<<~RUBY)
        foo(if condition
              do_x
              do_z
              ^^^^ Move `do_z` out of the conditional.
            else
              do_y
              do_z
              ^^^^ Move `do_z` out of the conditional.
            end)
      RUBY

      expect_no_corrections
    end
  end

  context 'when the conditional is an array element' do
    it 'registers an offense but does not correct' do
      expect_offense(<<~RUBY)
        [if condition
           do_z
           ^^^^ Move `do_z` out of the conditional.
           do_x
         else
           do_z
           ^^^^ Move `do_z` out of the conditional.
           do_y
         end]
      RUBY

      expect_no_corrections
    end
  end

  context 'when the assignment of the conditional is used as a method argument' do
    it 'registers an offense but does not correct' do
      expect_offense(<<~RUBY)
        foo(x = case condition
                when 1
                  do_z
                  ^^^^ Move `do_z` out of the conditional.
                  do_x
                else
                  do_z
                  ^^^^ Move `do_z` out of the conditional.
                  do_y
                end)
      RUBY

      expect_no_corrections
    end
  end

  context 'when the conditional is interpolated' do
    it 'registers and corrects an offense' do
      expect_offense(<<~'RUBY')
        "#{if condition
             do_x
             do_z
             ^^^^ Move `do_z` out of the conditional.
           else
             do_y
             do_z
             ^^^^ Move `do_z` out of the conditional.
           end}"
      RUBY

      expect_correction(<<~'RUBY')
        "#{if condition
             do_x
           else
             do_y
           end
           do_z}"
      RUBY
    end
  end

  context 'when the conditional is parenthesized' do
    it 'registers and corrects an offense' do
      expect_offense(<<~RUBY)
        foo = 1 if (if condition
                      do_z
                      ^^^^ Move `do_z` out of the conditional.
                      do_x
                    else
                      do_z
                      ^^^^ Move `do_z` out of the conditional.
                      do_y
                    end)
      RUBY

      expect_correction(<<~RUBY)
        foo = 1 if (do_z
                    if condition
                      do_x
                    else
                      do_y
                    end)
      RUBY
    end
  end

  context 'when the conditional is the body of a `rescue` modifier' do
    it 'registers an offense but does not correct' do
      expect_offense(<<~RUBY)
        if condition
          do_x
          do_z
          ^^^^ Move `do_z` out of the conditional.
        else
          do_y
          do_z
          ^^^^ Move `do_z` out of the conditional.
        end rescue nil
      RUBY

      expect_no_corrections
    end
  end

  context 'when the conditional is the body of an endless method' do
    it 'registers an offense but does not correct', :ruby30 do
      expect_offense(<<~RUBY)
        def foo = if condition
                    do_z
                    ^^^^ Move `do_z` out of the conditional.
                    do_x
                  else
                    do_z
                    ^^^^ Move `do_z` out of the conditional.
                    do_y
                  end
      RUBY

      expect_no_corrections
    end
  end

  context 'when the conditional is the body of a `rescue` clause' do
    it 'registers and corrects an offense' do
      expect_offense(<<~RUBY)
        begin
          foo
        rescue
          if condition
            do_x
            do_z
            ^^^^ Move `do_z` out of the conditional.
          else
            do_y
            do_z
            ^^^^ Move `do_z` out of the conditional.
          end
        end
      RUBY

      expect_correction(<<~RUBY)
        begin
          foo
        rescue
          if condition
            do_x
          else
            do_y
          end
          do_z
        end
      RUBY
    end
  end

  context 'when the conditional is the body of a block' do
    it 'registers and corrects an offense' do
      expect_offense(<<~RUBY)
        foo do
          if condition
            do_z
            ^^^^ Move `do_z` out of the conditional.
            do_x
          else
            do_z
            ^^^^ Move `do_z` out of the conditional.
            do_y
          end
        end
      RUBY

      expect_correction(<<~RUBY)
        foo do
          do_z
          if condition
            do_x
          else
            do_y
          end
        end
      RUBY
    end
  end

  context 'with empty parentheses' do
    it 'does not raise any error when using empty brace in the both parentheses' do
      expect_no_offenses(<<~RUBY)
        if condition
          ()
        else
          ()
        end
      RUBY
    end

    it 'does not raise any error when using empty parentheses in the `if` branch' do
      expect_no_offenses(<<~RUBY)
        if condition
          ()
        else
          foo
        end
      RUBY
    end

    it 'does not raise any error when using empty parentheses in the `else` branch' do
      expect_no_offenses(<<~RUBY)
        if condition
          foo
        else
          ()
        end
      RUBY
    end
  end

  context 'with a ternary' do
    it 'registers an offense' do
      expect_offense(<<~RUBY)
        x ? y : y
                ^ Move `y` out of the conditional.
            ^ Move `y` out of the conditional.
      RUBY

      expect_no_corrections
    end
  end

  context 'when the result of the conditional is assigned' do
    context 'with identical trailing lines' do
      context 'with `if`' do
        it 'registers an offense and corrects' do
          expect_offense(<<~RUBY)
            x = if foo
              bar
              ^^^ Move `bar` out of the conditional.
            else
              bar
              ^^^ Move `bar` out of the conditional.
            end
          RUBY

          expect_correction(<<~RUBY)
            if foo
            else
            end
            x = bar
          RUBY
        end
      end

      context 'with a ternary' do
        it 'registers an offense but does not correct' do
          expect_offense(<<~RUBY)
            x = foo ? bar : bar
                      ^^^ Move `bar` out of the conditional.
                            ^^^ Move `bar` out of the conditional.
          RUBY

          expect_no_corrections
        end
      end

      context 'with `return`' do
        it 'registers an offense but does not correct' do
          expect_offense(<<~RUBY)
            x = case foo
                when 1
                  bar
                  return
                  ^^^^^^ Move `return` out of the conditional.
                else
                  baz
                  return
                  ^^^^^^ Move `return` out of the conditional.
                end
          RUBY

          expect_no_corrections
        end
      end

      context 'with `next` and an operator assignment' do
        it 'registers an offense but does not correct' do
          expect_offense(<<~RUBY)
            x ||= case foo
                  in 1
                    bar
                    next
                    ^^^^ Move `next` out of the conditional.
                  else
                    baz
                    next
                    ^^^^ Move `next` out of the conditional.
                  end
          RUBY

          expect_no_corrections
        end
      end

      context 'with `return` in a modifier `if`' do
        it 'registers an offense but does not correct' do
          expect_offense(<<~RUBY)
            x = if foo
                  bar
                  return if qux
                  ^^^^^^^^^^^^^ Move `return if qux` out of the conditional.
                else
                  baz
                  return if qux
                  ^^^^^^^^^^^^^ Move `return if qux` out of the conditional.
                end
          RUBY

          expect_no_corrections
        end
      end

      context 'with `return` in parentheses used as a receiver' do
        it 'registers an offense but does not correct' do
          expect_offense(<<~RUBY)
            (case foo
            when bar
              return
              ^^^^^^ Move `return` out of the conditional.
            else
              return
              ^^^^^^ Move `return` out of the conditional.
            end).to_s
          RUBY

          expect_no_corrections
        end
      end

      context 'with `return` in a `begin` block used as a receiver' do
        it 'registers an offense but does not correct' do
          expect_offense(<<~RUBY)
            begin
              case foo
              when bar
                return
                ^^^^^^ Move `return` out of the conditional.
              else
                return
                ^^^^^^ Move `return` out of the conditional.
              end
            end.to_s
          RUBY

          expect_no_corrections
        end
      end

      context 'with `return` in a `begin` block whose value is not used' do
        it 'registers an offense and corrects' do
          expect_offense(<<~RUBY)
            begin
              case foo
              when bar
                return
                ^^^^^^ Move `return` out of the conditional.
              else
                return
                ^^^^^^ Move `return` out of the conditional.
              end
            end
            qux
          RUBY

          expect_correction(<<~RUBY)
            begin
              case foo
              when bar
              else
              end
              return
            end
            qux
          RUBY
        end
      end

      context 'with `next` in a block' do
        it 'registers an offense and corrects' do
          expect_offense(<<~RUBY)
            x = case foo
                when bar
                  items.each { next }
                  ^^^^^^^^^^^^^^^^^^^ Move `items.each { next }` out of the conditional.
                else
                  items.each { next }
                  ^^^^^^^^^^^^^^^^^^^ Move `items.each { next }` out of the conditional.
                end
          RUBY

          expect_correction(<<~RUBY)
            case foo
                when bar
                else
                end
            x = items.each { next }
          RUBY
        end
      end

      context 'with `case`' do
        it 'registers an offense and corrects' do
          expect_offense(<<~RUBY)
            x = case something
            when :a
              bar
              ^^^ Move `bar` out of the conditional.
            when :b
              bar
              ^^^ Move `bar` out of the conditional.
            else
              bar
              ^^^ Move `bar` out of the conditional.
            end
          RUBY

          expect_correction(<<~RUBY)
            case something
            when :a
            when :b
            else
            end
            x = bar
          RUBY
        end
      end

      context 'with pattern matching', :ruby27 do
        it 'registers an offense and corrects' do
          expect_offense(<<~RUBY)
            x = case something
            in :a
              bar
              ^^^ Move `bar` out of the conditional.
            in :b
              bar
              ^^^ Move `bar` out of the conditional.
            else
              bar
              ^^^ Move `bar` out of the conditional.
            end
          RUBY

          expect_correction(<<~RUBY)
            case something
            in :a
            in :b
            else
            end
            x = bar
          RUBY
        end
      end
    end

    context 'with identical leading lines' do
      context 'with `if`' do
        it 'registers an offense and corrects' do
          expect_offense(<<~RUBY)
            x = if foo
              bar
              ^^^ Move `bar` out of the conditional.
              do_x(1)
            else
              bar
              ^^^ Move `bar` out of the conditional.
              do_x(2)
            end
          RUBY

          expect_correction(<<~RUBY)
            bar
            x = if foo
              do_x(1)
            else
              do_x(2)
            end
          RUBY
        end
      end

      context 'with `case`' do
        it 'registers an offense and corrects' do
          expect_offense(<<~RUBY)
            x = case something
            when :a
              bar
              ^^^ Move `bar` out of the conditional.
              do_x(1)
            when :b
              bar
              ^^^ Move `bar` out of the conditional.
              do_x(2)
            else
              bar
              ^^^ Move `bar` out of the conditional.
              do_x(3)
            end
          RUBY

          expect_correction(<<~RUBY)
            bar
            x = case something
            when :a
              do_x(1)
            when :b
              do_x(2)
            else
              do_x(3)
            end
          RUBY
        end
      end

      context 'with pattern matching', :ruby27 do
        it 'registers an offense and corrects' do
          expect_offense(<<~RUBY)
            x = case something
            in :a
              bar
              ^^^ Move `bar` out of the conditional.
              do_x(1)
            in :b
              bar
              ^^^ Move `bar` out of the conditional.
              do_x(2)
            else
              bar
              ^^^ Move `bar` out of the conditional.
              do_x(3)
            end
          RUBY

          expect_correction(<<~RUBY)
            bar
            x = case something
            in :a
              do_x(1)
            in :b
              do_x(2)
            else
              do_x(3)
            end
          RUBY
        end
      end
    end

    context 'with `if` in non-modifier form with `then`' do
      context 'when expression is on the same line as `then`' do
        it 'registers an offense' do
          expect_offense(<<~RUBY)
            def fixed_point(value)
              if value then value
                            ^^^^^ Move `value` out of the conditional.
              else value
                   ^^^^^ Move `value` out of the conditional.
              end
            end
          RUBY

          expect_no_corrections
        end

        it 'registers an offense when `else` branch is not inlined' do
          expect_offense(<<~RUBY)
            def fixed_point(value)
              if value then value
                            ^^^^^ Move `value` out of the conditional.
              else
                value
                ^^^^^ Move `value` out of the conditional.
              end
            end
          RUBY

          expect_no_corrections
        end
      end

      context 'when expression is on the next line' do
        it 'registers an offense' do
          expect_offense(<<~RUBY)
            def fixed_point(value)
              if value then
                value
                ^^^^^ Move `value` out of the conditional.
              else value
                   ^^^^^ Move `value` out of the conditional.
              end
            end
          RUBY

          expect_no_corrections
        end
      end
    end
  end
end
