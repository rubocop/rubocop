# frozen_string_literal: true

RSpec.describe RuboCop::Cop::Style::MultilineTernaryOperator, :config do
  it 'registers an offense and corrects when the if branch and the else branch are ' \
     'on a separate line from the condition' do
    expect_offense(<<~RUBY)
      a = cond ?
          ^^^^^^ Avoid multi-line ternary operators, use `if` or `unless` instead.
        b : c
    RUBY

    expect_correction(<<~RUBY)
      a = if cond
        b
      else
        c
      end
    RUBY
  end

  it 'registers an offense and corrects when the false branch is on a separate line and assigning a return value' do
    expect_offense(<<~RUBY)
      a = cond ? b :
          ^^^^^^^^^^ Avoid multi-line ternary operators, use `if` or `unless` instead.
          c
    RUBY

    expect_correction(<<~RUBY)
      a = if cond
        b
      else
        c
      end
    RUBY
  end

  it 'registers an offense and corrects when the false branch is on a separate line' do
    expect_offense(<<~RUBY)
      cond ? b :
      ^^^^^^^^^^ Avoid multi-line ternary operators, use `if` or `unless` instead.
      c
    RUBY

    expect_correction(<<~RUBY)
      if cond
        b
      else
        c
      end
    RUBY
  end

  it 'registers an offense and corrects when nesting multiline ternary operators' do
    expect_offense(<<~RUBY)
      cond_a? ? foo :
      ^^^^^^^^^^^^^^^ Avoid multi-line ternary operators, use `if` or `unless` instead.
        cond_b? ? bar :
        ^^^^^^^^^^^^^^^ Avoid multi-line ternary operators, use `if` or `unless` instead.
          cond_c? ? baz : qux
    RUBY

    expect_correction(<<~RUBY)
      if cond_a?
        foo
      else
        if cond_b?
        bar
      else
        cond_c? ? baz : qux
      end
      end
    RUBY
  end

  it 'registers an offense and corrects when everything is on a separate line' do
    expect_offense(<<~RUBY)
      a = cond ?
          ^^^^^^ Avoid multi-line ternary operators, use `if` or `unless` instead.
          b :
          c
    RUBY

    expect_correction(<<~RUBY)
      a = if cond
        b
      else
        c
      end
    RUBY
  end

  it 'registers an offense and corrects when condition is multiline' do
    expect_offense(<<~RUBY)
      a =
        b ==
        ^^^^ Avoid multi-line ternary operators, use `if` or `unless` instead.
          c ? d : e
    RUBY

    expect_correction(<<~RUBY)
      a =
        if b ==
          c
        d
      else
        e
      end
    RUBY
  end

  it 'registers an offense and corrects when condition is multiline and using hash key assignment' do
    expect_offense(<<~RUBY)
      a[:a] =
        b ==
        ^^^^ Avoid multi-line ternary operators, use `if` or `unless` instead.
          c ? d : e
    RUBY

    expect_correction(<<~RUBY)
      a[:a] =
        if b ==
          c
        d
      else
        e
      end
    RUBY
  end

  it 'registers an offense and corrects when condition is multiline and using assignment method' do
    expect_offense(<<~RUBY)
      a.foo =
        b ==
        ^^^^ Avoid multi-line ternary operators, use `if` or `unless` instead.
          c ? d : e
    RUBY

    expect_correction(<<~RUBY)
      a.foo =
        if b ==
          c
        d
      else
        e
      end
    RUBY
  end

  it 'does not register an offense when using a method call as a ternary operator condition with a line break ' \
     'between receiver and method' do
    # NOTE: Redundant line break is corrected by `Layout/RedundantLineBreak`.
    expect_no_offenses(<<~RUBY)
      do_something(arg
                     .foo ? bar : baz)
    RUBY
  end

  it 'registers an offense and corrects when returning a multiline ternary operator expression with `return`' do
    expect_offense(<<~RUBY)
      return cond ?
             ^^^^^^ Avoid multi-line ternary operators, use single-line instead.
             foo :
             bar
    RUBY

    expect_correction(<<~RUBY)
      return cond ? foo : bar
    RUBY
  end

  context 'Ruby <= 3.2', :ruby32, unsupported_on: :prism do
    it 'registers an offense and corrects when returning a multiline ternary operator expression with `break`' do
      expect_offense(<<~RUBY)
        break cond ?
              ^^^^^^ Avoid multi-line ternary operators, use single-line instead.
              foo :
              bar
      RUBY

      expect_correction(<<~RUBY)
        break cond ? foo : bar
      RUBY
    end

    it 'registers an offense and corrects when returning a multiline ternary operator expression with `next`' do
      expect_offense(<<~RUBY)
        next cond ?
             ^^^^^^ Avoid multi-line ternary operators, use single-line instead.
             foo :
             bar
      RUBY

      expect_correction(<<~RUBY)
        next cond ? foo : bar
      RUBY
    end
  end

  it 'registers an offense and corrects when returning a multiline ternary operator expression with method call' do
    expect_offense(<<~RUBY)
      do_something cond ?
                   ^^^^^^ Avoid multi-line ternary operators, use single-line instead.
                   foo :
                   bar
    RUBY

    expect_correction(<<~RUBY)
      do_something cond ? foo : bar
    RUBY
  end

  it 'registers an offense and corrects when returning a multiline ternary operator expression with safe navigation method call' do
    expect_offense(<<~RUBY)
      obj&.do_something cond ?
                        ^^^^^^ Avoid multi-line ternary operators, use single-line instead.
                        foo :
                        bar
    RUBY

    expect_correction(<<~RUBY)
      obj&.do_something cond ? foo : bar
    RUBY
  end

  it 'registers an offense and corrects when passing a multiline ternary operator expression to `yield`' do
    expect_offense(<<~RUBY)
      def foo
        yield cond ?
              ^^^^^^ Avoid multi-line ternary operators, use single-line instead.
              foo :
              bar
      end
    RUBY

    expect_correction(<<~RUBY)
      def foo
        yield cond ? foo : bar
      end
    RUBY
  end

  it 'registers an offense and corrects when passing a multiline ternary operator expression to `super`' do
    expect_offense(<<~RUBY)
      def foo
        super cond ?
              ^^^^^^ Avoid multi-line ternary operators, use single-line instead.
              foo :
              bar
      end
    RUBY

    expect_correction(<<~RUBY)
      def foo
        super cond ? foo : bar
      end
    RUBY
  end

  it 'registers an offense and corrects when passing a multiline ternary operator expression to `defined?`' do
    expect_offense(<<~RUBY)
      defined? cond ?
               ^^^^^^ Avoid multi-line ternary operators, use single-line instead.
               foo :
               bar
    RUBY

    expect_correction(<<~RUBY)
      defined? cond ? foo : bar
    RUBY
  end

  it 'registers an offense and corrects when passing a multiline ternary operator expression to `defined?` with parentheses' do
    expect_offense(<<~RUBY)
      defined?(cond ?
               ^^^^^^ Avoid multi-line ternary operators, use `if` or `unless` instead.
               foo :
               bar)
    RUBY

    expect_correction(<<~RUBY)
      defined?(if cond
        foo
      else
        bar
      end)
    RUBY
  end

  it 'accepts a single line ternary operator expression' do
    expect_no_offenses('a = cond ? b : c')
  end

  it 'does not register an offense when the body of a heredoc in the if branch follows the else branch' do
    expect_no_offenses(<<~RUBY)
      cond ? foo(
        <<~EOS, bar) : baz
          text
        EOS
    RUBY
  end

  it 'does not register an offense when the body of a heredoc in the if branch precedes the else branch' do
    expect_no_offenses(<<~RUBY)
      cond ? foo(<<~EOS) :
        text
      EOS
        bar
    RUBY
  end

  it 'registers an offense and corrects when the body of a heredoc in the if branch follows the ternary operator of `return`' do
    expect_offense(<<~RUBY)
      return cond ?
             ^^^^^^ Avoid multi-line ternary operators, use single-line instead.
        foo(<<~EOS) : baz
          text
        EOS
    RUBY

    expect_correction(<<~RUBY)
      return cond ? foo(<<~EOS) : baz
          text
        EOS
    RUBY
  end

  it 'does not register an offense when the body of a heredoc in the condition precedes the branches of `return`' do
    expect_no_offenses(<<~RUBY)
      return foo(<<~EOS) ?
        text
      EOS
        bar : baz
    RUBY
  end

  it 'does not register an offense when the body of a heredoc in an earlier argument is between the lines of the ternary operator' do
    expect_no_offenses(<<~RUBY)
      foo(<<~EOS, cond ?
        text
      EOS
        bar : baz)
    RUBY
  end

  it 'registers an offense and corrects when the body of a heredoc in an earlier argument precedes the ternary operator' do
    expect_offense(<<~RUBY)
      foo(<<~EOS,
        text
      EOS
        cond ?
        ^^^^^^ Avoid multi-line ternary operators, use single-line instead.
        bar : baz)
    RUBY

    expect_correction(<<~RUBY)
      foo(<<~EOS,
        text
      EOS
        cond ? bar : baz)
    RUBY
  end

  it 'registers an offense and corrects when the body of a heredoc is inside the if branch' do
    expect_offense(<<~RUBY)
      cond ? foo(
      ^^^^^^^^^^^ Avoid multi-line ternary operators, use `if` or `unless` instead.
        <<~EOS, bar
          text
        EOS
      ) : baz
    RUBY

    expect_correction(<<~RUBY)
      if cond
        foo(
        <<~EOS, bar
          text
        EOS
      )
      else
        baz
      end
    RUBY
  end

  it 'registers an offense and corrects when the if branch and the else branch are ' \
     'on a separate line from the condition and not contains a comment' do
    expect_offense(<<~RUBY)
      # comment a
      a = cond ?
          ^^^^^^ Avoid multi-line ternary operators, use `if` or `unless` instead.
        b : c # comment b
      # comment c
    RUBY

    expect_correction(<<~RUBY)
      # comment a
      a = if cond
        b
      else
        c
      end # comment b
      # comment c
    RUBY
  end

  it 'does not copy a branch comment when collapsing a ternary' do
    expect_offense(<<~RUBY)
      save(ok ? # keep
           ^^^^^^^^^^^ Avoid multi-line ternary operators, use single-line instead.
        [1, # keep
         2] : [])
    RUBY

    expect_correction(<<~RUBY)
      # keep
      save(ok ? [1, # keep
         2] : [])
    RUBY
  end

  it 'moves a comment before the return rather than between return and the call' do
    expect_offense(<<~RUBY)
      def foo
        return bar(ok ? # note
                   ^^^^^^^^^^^ Avoid multi-line ternary operators, use single-line instead.
          1 : 2)
      end
    RUBY

    expect_correction(<<~RUBY)
      def foo
        # note
        return bar(ok ? 1 : 2)
      end
    RUBY
  end

  it 'keeps a comment out of the string when the call is interpolated' do
    expect_offense(<<~'RUBY')
      message = "result:
      #{bar(ok ? # note
            ^^^^^^^^^^^ Avoid multi-line ternary operators, use single-line instead.
        1 : 2)}"
    RUBY

    expect_correction(<<~'RUBY')
      # note
      message = "result:
      #{bar(ok ? 1 : 2)}"
    RUBY
  end

  it 'keeps a line continuation between return and the call' do
    expect_offense(<<~'RUBY')
      return \
        bar(ok ? # note
            ^^^^^^^^^^^ Avoid multi-line ternary operators, use single-line instead.
          1 : 2)
    RUBY

    expect_correction(<<~'RUBY')
      # note
      return \
        bar(ok ? 1 : 2)
    RUBY
  end

  it 'keeps a block comment at the start of the line in an indented method body' do
    expect_offense(<<~RUBY)
      def foo
        return bar(ok ?
                   ^^^^ Avoid multi-line ternary operators, use single-line instead.
      =begin
      note
      =end
          1 : 2)
      end
    RUBY

    expect_correction(<<~RUBY)
      def foo
      =begin
      note
      =end
        return bar(ok ? 1 : 2)
      end
    RUBY
  end

  it 'does not turn a single-line directive into a block directive' do
    expect_offense(<<~RUBY)
      return bar(ok ? # rubocop:disable Lint/Void
                 ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Avoid multi-line ternary operators, use single-line instead.
        1 : 2)
    RUBY

    expect_no_corrections
  end

  it 'moves a plain comment before a standalone ternary' do
    expect_offense(<<~RUBY)
      ready? ? # note
      ^^^^^^^^^^^^^^^ Avoid multi-line ternary operators, use `if` or `unless` instead.
        yes : no
    RUBY

    expect_correction(<<~RUBY)
      # note
      if ready?
        yes
      else
        no
      end
    RUBY
  end

  it 'does not move a comment before a standalone ternary' do
    expect_offense(<<~RUBY)
      ready? ? # frozen_string_literal: true
      ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Avoid multi-line ternary operators, use `if` or `unless` instead.
        'yes' : 'no'
    RUBY

    expect_no_corrections
  end

  it 'does not turn a comment between branches into an encoding directive' do
    expect_offense(<<~RUBY)
      save((ok && # marker
           ^^^^^^^^^^^^^^^ Avoid multi-line ternary operators, use single-line instead.
        ready?) ? # encoding: US-ASCII
        ["é"] : [])
    RUBY

    expect_no_corrections
  end

  it 'does not copy a condition comment when converting to an `if`' do
    expect_offense(<<~RUBY)
      result = ready?(
               ^^^^^^^ Avoid multi-line ternary operators, use `if` or `unless` instead.
        first, # keep
        last
      ) ?
        yes : no
    RUBY

    expect_correction(<<~RUBY)
      result = if ready?(
        first, # keep
        last
      )
        yes
      else
        no
      end
    RUBY
  end

  it 'registers an offense and corrects when if branch and the else branch are ' \
     'on a separate line from the condition and contains a comment' do
    expect_offense(<<~RUBY)
      a = cond ? # comment a
          ^^^^^^^^^^^^^^^^^^ Avoid multi-line ternary operators, use `if` or `unless` instead.
        # comment b
        b : c

      a = cond ?
          ^^^^^^ Avoid multi-line ternary operators, use `if` or `unless` instead.
        b : # comment
        c

      a = cond ? b : # comment
          ^^^^^^^^^^^^^^^^^^^^ Avoid multi-line ternary operators, use `if` or `unless` instead.
        c
    RUBY

    expect_correction(<<~RUBY)
      # comment a
      # comment b
      a = if cond
        b
      else
        c
      end

      # comment
      a = if cond
        b
      else
        c
      end

      # comment
      a = if cond
        b
      else
        c
      end
    RUBY
  end
end
