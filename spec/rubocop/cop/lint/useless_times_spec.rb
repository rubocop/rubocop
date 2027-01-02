# frozen_string_literal: true

RSpec.describe RuboCop::Cop::Lint::UselessTimes, :config do
  it 'registers an offense and corrects with 0.times' do
    expect_offense(<<~RUBY)
      0.times { something }
      ^^^^^^^^^^^^^^^^^^^^^ Useless call to `0.times` detected.
    RUBY

    expect_correction('')
  end

  it 'registers an offense and corrects with 0.times with block arg' do
    expect_offense(<<~RUBY)
      0.times { |i| something(i) }
      ^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Useless call to `0.times` detected.
    RUBY

    expect_correction('')
  end

  it 'registers an offense and corrects with negative times' do
    expect_offense(<<~RUBY)
      -1.times { something }
      ^^^^^^^^^^^^^^^^^^^^^^ Useless call to `-1.times` detected.
    RUBY

    expect_correction('')
  end

  it 'registers an offense and corrects with negative times with block arg' do
    expect_offense(<<~RUBY)
      -1.times { |i| something(i) }
      ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Useless call to `-1.times` detected.
    RUBY

    expect_correction('')
  end

  it 'registers an offense and corrects with 1.times' do
    expect_offense(<<~RUBY)
      1.times { something }
      ^^^^^^^^^^^^^^^^^^^^^ Useless call to `1.times` detected.
    RUBY

    expect_correction(<<~RUBY)
      something
    RUBY
  end

  it 'registers an offense and corrects with 1.times with block arg' do
    expect_offense(<<~RUBY)
      1.times { |i| something(i) }
      ^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Useless call to `1.times` detected.
    RUBY

    expect_correction(<<~RUBY)
      something(0)
    RUBY
  end

  it 'registers an offense and corrects with 1.times with a numbered parameter', :ruby27 do
    expect_offense(<<~RUBY)
      1.times { something(_1) }
      ^^^^^^^^^^^^^^^^^^^^^^^^^ Useless call to `1.times` detected.
    RUBY

    expect_correction(<<~RUBY)
      something(0)
    RUBY
  end

  it 'registers an offense and corrects with 1.times with an `it` parameter', :ruby34 do
    expect_offense(<<~RUBY)
      1.times { something(it) }
      ^^^^^^^^^^^^^^^^^^^^^^^^^ Useless call to `1.times` detected.
    RUBY

    expect_correction(<<~RUBY)
      something(0)
    RUBY
  end

  it 'replaces references to the block argument without changing other uses of its name' do
    expect_offense(<<~'RUBY')
      1.times do |i|
      ^^^^^^^^^^^^^^ Useless call to `1.times` detected.
        log.i(:i, "i = #{i}")
        items.each { use(i) }
      end
    RUBY

    expect_correction(<<~'RUBY')
      log.i(:i, "i = #{0}")
      items.each { use(0) }
    RUBY
  end

  it 'does not replace a shadowed block argument' do
    expect_offense(<<~RUBY)
      1.times do |i|
      ^^^^^^^^^^^^^^ Useless call to `1.times` detected.
        items.each { |i| log(i) }
      end
    RUBY

    expect_no_corrections
  end

  it 'does not replace an omitted hash value with an integer key', :ruby31 do
    expect_offense(<<~RUBY)
      1.times do |i|
      ^^^^^^^^^^^^^^ Useless call to `1.times` detected.
        log(i:)
      end
    RUBY

    expect_no_corrections
  end

  it 'registers an offense but does not correct with 1.times with method chain' do
    expect_offense(<<~RUBY)
      1.times.reverse_each do
      ^^^^^^^ Useless call to `1.times` detected.
        foo
      end
    RUBY

    expect_no_corrections
  end

  it 'registers an offense and corrects when 1.times with empty block argument' do
    expect_offense(<<~RUBY)
      def foo
        1.times do
        ^^^^^^^^^^ Useless call to `1.times` detected.
        end
      end
    RUBY

    expect_correction(<<~RUBY)
      def foo
      end
    RUBY
  end

  it 'registers an offense and corrects when there is a blank line in the method definition' do
    expect_offense(<<~RUBY)
      def foo
        1.times do
        ^^^^^^^^^^ Useless call to `1.times` detected.
          bar

          baz
        end
      end
    RUBY

    expect_correction(<<~RUBY)
      def foo
        bar

        baz
      end
    RUBY
  end

  it 'does not register an offense for an integer > 1' do
    expect_no_offenses(<<~RUBY)
      2.times { |i| puts i }
    RUBY
  end

  context 'short-form method' do
    it 'registers an offense and corrects with 0.times' do
      expect_offense(<<~RUBY)
        0.times(&:something)
        ^^^^^^^^^^^^^^^^^^^^ Useless call to `0.times` detected.
      RUBY

      expect_correction('')
    end

    it 'registers an offense and corrects with negative times' do
      expect_offense(<<~RUBY)
        -1.times(&:something)
        ^^^^^^^^^^^^^^^^^^^^^ Useless call to `-1.times` detected.
      RUBY

      expect_correction('')
    end

    it 'registers an offense and corrects with 1.times' do
      expect_offense(<<~RUBY)
        1.times(&:something)
        ^^^^^^^^^^^^^^^^^^^^ Useless call to `1.times` detected.
      RUBY

      expect_correction(<<~RUBY)
        something
      RUBY
    end

    it 'does not register an offense for an integer > 1' do
      expect_no_offenses(<<~RUBY)
        2.times(&:something)
      RUBY
    end

    it 'does not adjust surrounding space' do
      expect_offense(<<~RUBY)
        precondition
        0.times(&:something)
        ^^^^^^^^^^^^^^^^^^^^ Useless call to `0.times` detected.
        postcondition
      RUBY

      expect_correction(<<~RUBY)
        precondition
        postcondition
      RUBY
    end
  end

  context 'multiline block' do
    it 'correctly handles a multiline block with 1.times' do
      expect_offense(<<~RUBY)
        1.times do |i|
        ^^^^^^^^^^^^^^ Useless call to `1.times` detected.
          do_something(i)
          do_something_else(i)
        end
      RUBY

      expect_correction(<<~RUBY)
        do_something(0)
        do_something_else(0)
      RUBY
    end

    it 'does not try to correct a block if the block arg is changed' do
      expect_offense(<<~RUBY)
        1.times do |i|
        ^^^^^^^^^^^^^^ Useless call to `1.times` detected.
          do_something(i)
          i += 1
          do_something_else(i)
        end
      RUBY

      expect_no_corrections
    end

    it 'does not try to correct a block if the block arg is reassigned' do
      expect_offense(<<~RUBY)
        1.times do |i|
        ^^^^^^^^^^^^^^ Useless call to `1.times` detected.
          do_something(i)
          i = i * 2
          do_something_else(i)
        end
      RUBY

      expect_no_corrections
    end

    it 'does not try to correct a block if the block arg is reassigned by rightward pattern matching', :ruby30 do
      expect_offense(<<~RUBY)
        1.times do |i|
        ^^^^^^^^^^^^^^ Useless call to `1.times` detected.
          do_something(i)
          foo => i
        end
      RUBY

      expect_no_corrections
    end

    it 'does not try to correct a block if the block arg is reassigned by a named capture' do
      expect_offense(<<~RUBY)
        1.times do |i|
        ^^^^^^^^^^^^^^ Useless call to `1.times` detected.
          do_something(i)
          /(?<i>\\d)/ =~ str
        end
      RUBY

      expect_no_corrections
    end

    it 'corrects a block if a named capture has another name than the block arg' do
      expect_offense(<<~RUBY)
        1.times do |i|
        ^^^^^^^^^^^^^^ Useless call to `1.times` detected.
          /(?<j>\\d)/ =~ str
        end
      RUBY

      expect_correction(<<~RUBY)
        /(?<j>\\d)/ =~ str
      RUBY
    end

    it 'does not try to correct a block if the block arg is changed in parallel assignment' do
      expect_offense(<<~RUBY)
        1.times do |i|
        ^^^^^^^^^^^^^^ Useless call to `1.times` detected.
          do_something(i)
          i, j = i * 2, i * 3
          do_something_else(i)
        end
      RUBY

      expect_no_corrections
    end

    it 'corrects a block that changes another lvar' do
      expect_offense(<<~RUBY)
        1.times do |i|
        ^^^^^^^^^^^^^^ Useless call to `1.times` detected.
          do_something(i)
          j = 1
          do_something_else(j)
        end
      RUBY

      expect_correction(<<~RUBY)
        do_something(0)
        j = 1
        do_something_else(j)
      RUBY
    end
  end

  context 'within indentation' do
    it 'corrects properly when removing single line' do
      expect_offense(<<~RUBY)
        def my_method
          0.times { do_something }
          ^^^^^^^^^^^^^^^^^^^^^^^^ Useless call to `0.times` detected.
        end
      RUBY

      expect_correction(<<~RUBY)
        def my_method
        end
      RUBY
    end

    it 'corrects properly when removing multiline' do
      expect_offense(<<~RUBY)
        def my_method
          0.times do
          ^^^^^^^^^^ Useless call to `0.times` detected.
            do_something
            do_something_else
          end
        end
      RUBY

      expect_correction(<<~RUBY)
        def my_method
        end
      RUBY
    end

    it 'corrects properly when replacing' do
      expect_offense(<<~RUBY)
        def my_method
          1.times do
          ^^^^^^^^^^ Useless call to `1.times` detected.
            do_something
            do_something_else
          end
        end
      RUBY

      expect_correction(<<~RUBY)
        def my_method
          do_something
          do_something_else
        end
      RUBY
    end

    it 'corrects properly when the block body is inconsistently indented' do
      expect_offense(<<~RUBY)
        def my_method
          1.times do
          ^^^^^^^^^^ Useless call to `1.times` detected.
              do_something
            foo = bar
            do_something_else(foo)
          end
        end
      RUBY

      expect_correction(<<~RUBY)
        def my_method
          do_something
          foo = bar
          do_something_else(foo)
        end
      RUBY
    end

    it 'keeps the indentation of a continuation line when the block body starts on the opening line' do
      expect_offense(<<~RUBY)
        1.times { do_something(
        ^^^^^^^^^^^^^^^^^^^^^^^ Useless call to `1.times` detected.
          foo) }
      RUBY

      expect_correction(<<~RUBY)
        do_something(
          foo)
      RUBY
    end

    it 'aligns the body lines when the block body starts on the opening line' do
      expect_offense(<<~RUBY)
        def my_method
          1.times { do_something
          ^^^^^^^^^^^^^^^^^^^^^^ Useless call to `1.times` detected.
                    do_something_else(
                      foo) }
        end
      RUBY

      expect_correction(<<~RUBY)
        def my_method
          do_something
          do_something_else(
            foo)
        end
      RUBY
    end

    it 'does not try to correct `0.times` as the value of an assignment' do
      expect_offense(<<~RUBY)
        x =
          0.times do
          ^^^^^^^^^^ Useless call to `0.times` detected.
            do_something
          end
      RUBY

      expect_no_corrections
    end

    it 'does not try to correct `0.times` as the body of an endless method', :ruby30 do
      expect_offense(<<~RUBY)
        def my_method =
          0.times { do_something }
          ^^^^^^^^^^^^^^^^^^^^^^^^ Useless call to `0.times` detected.
      RUBY

      expect_no_corrections
    end

    it 'does not try to correct `1.times` as an array element' do
      expect_offense(<<~RUBY)
        [
          1.times do
          ^^^^^^^^^^ Useless call to `1.times` detected.
            do_something
            do_something_else
          end
        ]
      RUBY

      expect_no_corrections
    end

    it 'does not try to correct `0.times` as a branch of a ternary operator' do
      expect_offense(<<~RUBY)
        x = condition ?
          0.times do
          ^^^^^^^^^^ Useless call to `0.times` detected.
            do_something
          end : 1
      RUBY

      expect_no_corrections
    end

    it 'does not try to correct `0.times` as a condition of `when`' do
      expect_offense(<<~RUBY)
        case
        when
          0.times do
          ^^^^^^^^^^ Useless call to `0.times` detected.
            do_something
          end
          foo
        end
      RUBY

      expect_no_corrections
    end

    it 'does not try to correct `0.times` in parentheses used as a value' do
      expect_offense(<<~RUBY)
        x = (
          0.times do
          ^^^^^^^^^^ Useless call to `0.times` detected.
            do_something
          end
        )
      RUBY

      expect_no_corrections
    end

    it 'does not try to correct `1.times` in a branch of `if` used as a value' do
      expect_offense(<<~RUBY)
        x = if condition
          1.times do
          ^^^^^^^^^^ Useless call to `1.times` detected.
            do_something
          end
        end
      RUBY

      expect_no_corrections
    end

    it 'does not try to correct `1.times` with multiple statements in modifier form' do
      expect_offense(<<~RUBY)
        1.times do
        ^^^^^^^^^^ Useless call to `1.times` detected.
          do_something
          do_something_else
        end if condition
      RUBY

      expect_no_corrections
    end

    it 'corrects `1.times` with a single statement in modifier form' do
      expect_offense(<<~RUBY)
        1.times do
        ^^^^^^^^^^ Useless call to `1.times` detected.
          do_something
        end if condition
      RUBY

      expect_correction(<<~RUBY)
        do_something if condition
      RUBY
    end

    it 'corrects `1.times` with an `it` parameter and a single statement in modifier form', :ruby34 do
      expect_offense(<<~RUBY)
        1.times do
        ^^^^^^^^^^ Useless call to `1.times` detected.
          do_something(it)
        end if condition
      RUBY

      expect_correction(<<~RUBY)
        do_something(0) if condition
      RUBY
    end

    it 'corrects `1.times` in the body of `when`' do
      expect_offense(<<~RUBY)
        case x
        when foo
          1.times do
          ^^^^^^^^^^ Useless call to `1.times` detected.
            do_something
          end
        end
      RUBY

      expect_correction(<<~RUBY)
        case x
        when foo
          do_something
        end
      RUBY
    end

    it 'corrects `1.times` in a block body' do
      expect_offense(<<~RUBY)
        foo do
          1.times do
          ^^^^^^^^^^ Useless call to `1.times` detected.
            do_something
            do_something_else
          end
        end
      RUBY

      expect_correction(<<~RUBY)
        foo do
          do_something
          do_something_else
        end
      RUBY
    end

    context 'inline `Integer#times` calls' do
      it 'does not try to correct `0.times`' do
        expect_offense(<<~RUBY)
          foo(0.times { do_something })
              ^^^^^^^^^^^^^^^^^^^^^^^^ Useless call to `0.times` detected.
        RUBY

        expect_no_corrections
      end

      it 'does not try to correct `1.times`' do
        expect_offense(<<~RUBY)
          foo(1.times { do_something })
              ^^^^^^^^^^^^^^^^^^^^^^^^ Useless call to `1.times` detected.
        RUBY

        expect_no_corrections
      end

      it 'does not try to correct `0.times` followed by code on the same line' do
        expect_offense(<<~'RUBY')
          "#{foo
          0.times { do_something }}"
          ^^^^^^^^^^^^^^^^^^^^^^^^ Useless call to `0.times` detected.
        RUBY

        expect_no_corrections
      end

      it 'does not try to correct `0.times` followed by a statement on the same line' do
        expect_offense(<<~RUBY)
          0.times { do_something }; foo
          ^^^^^^^^^^^^^^^^^^^^^^^^ Useless call to `0.times` detected.
        RUBY

        expect_no_corrections
      end

      it 'corrects `1.times` followed by code on the same line' do
        expect_offense(<<~'RUBY')
          "#{foo
          1.times do
          ^^^^^^^^^^ Useless call to `1.times` detected.
            do_something
          end; bar}"
        RUBY

        expect_correction(<<~'RUBY')
          "#{foo
          do_something; bar}"
        RUBY
      end

      it 'does not try to correct `1.times` as the value of an interpolation' do
        expect_offense(<<~'RUBY')
          "#{foo
          1.times do
          ^^^^^^^^^^ Useless call to `1.times` detected.
            do_something
          end}"
        RUBY

        expect_no_corrections
      end

      it 'corrects `1.times` followed by a statement on the same line' do
        expect_offense(<<~RUBY)
          1.times { do_something }; foo
          ^^^^^^^^^^^^^^^^^^^^^^^^ Useless call to `1.times` detected.
        RUBY

        expect_correction(<<~RUBY)
          do_something; foo
        RUBY
      end

      it 'corrects `0.times` followed by a comment' do
        expect_offense(<<~RUBY)
          foo
          0.times { do_something } # comment
          ^^^^^^^^^^^^^^^^^^^^^^^^ Useless call to `0.times` detected.
        RUBY

        expect_correction(<<~RUBY)
          foo
        RUBY
      end

      it 'registers an offense for 1.times without block' do
        expect_offense(<<~RUBY)
          1.times
          ^^^^^^^ Useless call to `1.times` detected.
        RUBY

        expect_no_corrections
      end
    end

    context 'when the block cannot be safely reduced to its body' do
      it 'does not correct a block whose body uses `next`' do
        expect_offense(<<~RUBY)
          1.times { next 42 }
          ^^^^^^^^^^^^^^^^^^^ Useless call to `1.times` detected.
        RUBY

        expect_no_corrections
      end

      it 'does not correct a block whose body uses `break`' do
        expect_offense(<<~RUBY)
          1.times { break }
          ^^^^^^^^^^^^^^^^^ Useless call to `1.times` detected.
        RUBY

        expect_no_corrections
      end

      it 'does not correct a block whose body uses `redo`' do
        expect_offense(<<~RUBY)
          1.times { redo }
          ^^^^^^^^^^^^^^^^ Useless call to `1.times` detected.
        RUBY

        expect_no_corrections
      end

      it 'does not correct a block with multiple arguments' do
        expect_offense(<<~RUBY)
          1.times { |i, j| do_something(i, j) }
          ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Useless call to `1.times` detected.
        RUBY

        expect_no_corrections
      end

      it 'does not correct a block with multiple numbered parameters', :ruby27 do
        expect_offense(<<~RUBY)
          1.times { do_something(_1, _2) }
          ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Useless call to `1.times` detected.
        RUBY

        expect_no_corrections
      end

      it 'does not correct an `it` block with a nested `it` block', :ruby34 do
        expect_offense(<<~RUBY)
          1.times { p it; [5].each { p it } }
          ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Useless call to `1.times` detected.
        RUBY

        expect_no_corrections
      end

      it 'does not correct a block with a single destructured argument' do
        expect_offense(<<~RUBY)
          1.times { |(a, b)| do_something(a, b) }
          ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Useless call to `1.times` detected.
        RUBY

        expect_no_corrections
      end

      it 'does not correct a block with a single splat argument' do
        expect_offense(<<~RUBY)
          1.times { |*a| do_something(a) }
          ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Useless call to `1.times` detected.
        RUBY

        expect_no_corrections
      end

      it 'does not correct a block without arguments whose body has a heredoc' do
        expect_offense(<<~RUBY)
          1.times do
          ^^^^^^^^^^ Useless call to `1.times` detected.
            do_something(<<~EOS)
              text
            EOS
          end
        RUBY

        expect_no_corrections
      end

      it 'does not correct a block with an argument whose body has a heredoc' do
        expect_offense(<<~RUBY)
          1.times do |i|
          ^^^^^^^^^^^^^^ Useless call to `1.times` detected.
            do_something(i, <<~EOS)
              text
            EOS
          end
        RUBY

        expect_no_corrections
      end

      it 'does not correct a block with a `rescue` clause' do
        expect_offense(<<~RUBY)
          1.times do
          ^^^^^^^^^^ Useless call to `1.times` detected.
            do_something
          rescue StandardError
            do_something_else
          end
        RUBY

        expect_no_corrections
      end

      it 'does not correct a block with an `ensure` clause' do
        expect_offense(<<~RUBY)
          1.times do
          ^^^^^^^^^^ Useless call to `1.times` detected.
            do_something
          ensure
            do_something_else
          end
        RUBY

        expect_no_corrections
      end

      it 'does not correct a block with an argument and an `ensure` clause' do
        expect_offense(<<~RUBY)
          1.times do |i|
          ^^^^^^^^^^^^^^ Useless call to `1.times` detected.
            do_something(i)
          ensure
            do_something_else
          end
        RUBY

        expect_no_corrections
      end

      it 'still corrects a block whose `next` is nested in an inner block' do
        expect_offense(<<~RUBY)
          1.times { [1, 2].each { next } }
          ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Useless call to `1.times` detected.
        RUBY

        expect_correction(<<~RUBY)
          [1, 2].each { next }
        RUBY
      end
    end
  end

  it 'corrects nested calls one at a time' do
    expect_offense(<<~RUBY)
      1.times do
      ^^^^^^^^^^ Useless call to `1.times` detected.
        1.times do
        ^^^^^^^^^^ Useless call to `1.times` detected.
          do_something
        end
      end
    RUBY

    expect_correction(<<~RUBY, loop: false)
      1.times do
        do_something
      end
    RUBY
  end

  it 'removes a `0.times` call that contains another useless call' do
    expect_offense(<<~RUBY)
      0.times do
      ^^^^^^^^^^ Useless call to `0.times` detected.
        1.times do
        ^^^^^^^^^^ Useless call to `1.times` detected.
          do_something
        end
      end
      foo
    RUBY

    expect_correction(<<~RUBY)
      foo
    RUBY
  end

  it 'corrects a nested call when the outer call cannot be corrected' do
    expect_offense(<<~RUBY)
      1.times do |i|
      ^^^^^^^^^^^^^^ Useless call to `1.times` detected.
        i += 1
        1.times do
        ^^^^^^^^^^ Useless call to `1.times` detected.
          do_something(i)
        end
      end
    RUBY

    expect_correction(<<~RUBY)
      1.times do |i|
        i += 1
        do_something(i)
      end
    RUBY
  end
end
