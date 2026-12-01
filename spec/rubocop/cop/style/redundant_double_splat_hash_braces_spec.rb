# frozen_string_literal: true

RSpec.describe RuboCop::Cop::Style::RedundantDoubleSplatHashBraces, :config do
  it 'registers an offense when using double splat hash braces' do
    expect_offense(<<~RUBY)
      do_something(**{foo: bar, baz: qux})
                   ^^^^^^^^^^^^^^^^^^^^^^ Remove the redundant double splat and braces, use keyword arguments directly.
    RUBY

    expect_correction(<<~RUBY)
      do_something(foo: bar, baz: qux)
    RUBY
  end

  it 'registers an offense when using nested double splat hash braces' do
    expect_offense(<<~RUBY)
      do_something(**{foo: bar, **{baz: qux}})
                                ^^^^^^^^^^^^ Remove the redundant double splat and braces, use keyword arguments directly.
                   ^^^^^^^^^^^^^^^^^^^^^^^^^^ Remove the redundant double splat and braces, use keyword arguments directly.
    RUBY

    expect_correction(<<~RUBY)
      do_something(foo: bar, baz: qux)
    RUBY
  end

  it 'registers an offense when using double splat in double splat hash braces' do
    expect_offense(<<~RUBY)
      do_something(**{foo: bar, **options})
                   ^^^^^^^^^^^^^^^^^^^^^^^ Remove the redundant double splat and braces, use keyword arguments directly.
    RUBY

    expect_correction(<<~RUBY)
      do_something(foo: bar, **options)
    RUBY
  end

  it 'registers an offense when using double splat hash braces with `merge` method call' do
    expect_offense(<<~RUBY)
      do_something(**{foo: bar, baz: qux}.merge(options))
                   ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Remove the redundant double splat and braces, use keyword arguments directly.
    RUBY

    expect_correction(<<~RUBY)
      do_something(foo: bar, baz: qux, **options)
    RUBY
  end

  it 'registers an offense when using double splat hash braces with `merge!` method call' do
    expect_offense(<<~RUBY)
      do_something(**{foo: bar, baz: qux}.merge!(options))
                   ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Remove the redundant double splat and braces, use keyword arguments directly.
    RUBY

    expect_correction(<<~RUBY)
      do_something(foo: bar, baz: qux, **options)
    RUBY
  end

  it 'registers an offense when using double splat hash braces with `merge` pair arguments method call' do
    expect_offense(<<~RUBY)
      do_something(**{foo: bar, baz: qux}.merge(x: y))
                   ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Remove the redundant double splat and braces, use keyword arguments directly.
    RUBY

    expect_correction(<<~RUBY)
      do_something(foo: bar, baz: qux, x: y)
    RUBY
  end

  it 'registers an offense when using double splat hash braces with a braced hash `merge` argument' do
    expect_offense(<<~RUBY)
      do_something(**{foo: bar}.merge({baz: qux}))
                   ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Remove the redundant double splat and braces, use keyword arguments directly.
    RUBY

    expect_correction(<<~RUBY)
      do_something(foo: bar, baz: qux)
    RUBY
  end

  it 'does not autocorrect when a merged hash contains a heredoc body' do
    expect_offense(<<~RUBY)
      notify(**{base: true}.merge({
             ^^^^^^^^^^^^^^^^^^^^^^ Remove the redundant double splat and braces, use keyword arguments directly.
        message: <<~TEXT
          hello
        TEXT
      }))
    RUBY

    expect_no_corrections
  end

  it "does not autocorrect when removing a brace would remove another argument's heredoc body" do
    expect_offense(<<~RUBY)
      notify(<<~TEXT, **{
                      ^^^ Remove the redundant double splat and braces, use keyword arguments directly.
        hello
      TEXT
        base: true
      })
    RUBY

    expect_no_corrections
  end

  it 'does not autocorrect when a merged hash contains an inline comment' do
    expect_offense(<<~RUBY)
      notify(**{base: true}&.merge!({
             ^^^^^^^^^^^^^^^^^^^^^^^^ Remove the redundant double splat and braces, use keyword arguments directly.
        status: :ok, # Keep the delivery status.
        priority: :high
      }))
    RUBY

    expect_no_corrections
  end

  it 'autocorrects when the heredoc body follows the merge call' do
    expect_offense(<<~RUBY)
      notify(**{base: true}.merge({message: <<~TEXT}))
             ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Remove the redundant double splat and braces, use keyword arguments directly.
        hello
      TEXT
    RUBY

    expect_correction(<<~RUBY)
      notify(base: true, message: <<~TEXT)
        hello
      TEXT
    RUBY
  end

  it 'autocorrects a multiline merged hash without removing a trailing comment' do
    expect_offense(<<~'RUBY')
      notify(**{base: true}.merge({
             ^^^^^^^^^^^^^^^^^^^^^^ Remove the redundant double splat and braces, use keyword arguments directly.
        status: "Order #{id}",
        priority: :high
      })) # Keep the delivery status.
    RUBY

    expect_correction(<<~'RUBY')
      notify(base: true, status: "Order #{id}", priority: :high) # Keep the delivery status.
    RUBY
  end

  it 'registers an offense when using double splat hash braces with `merge` safe navigation method call' do
    expect_offense(<<~RUBY)
      do_something(**{foo: bar, baz: qux}&.merge(options))
                   ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Remove the redundant double splat and braces, use keyword arguments directly.
    RUBY

    expect_correction(<<~RUBY)
      do_something(foo: bar, baz: qux, **options)
    RUBY
  end

  it 'registers an offense when using double splat hash braces with `merge` method call twice' do
    expect_offense(<<~RUBY)
      do_something(**{ foo: bar }.merge(options))
                   ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Remove the redundant double splat and braces, use keyword arguments directly.
      do_something(**{ baz: qux }.merge(options))
                   ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Remove the redundant double splat and braces, use keyword arguments directly.
    RUBY

    expect_correction(<<~RUBY)
      do_something(foo: bar, **options)
      do_something(baz: qux, **options)
    RUBY
  end

  it 'registers an offense when using double splat hash braces with `merge` multiple arguments method call' do
    expect_offense(<<~RUBY)
      do_something(**{foo: bar, baz: qux}.merge(options1, options2))
                   ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Remove the redundant double splat and braces, use keyword arguments directly.
    RUBY

    expect_correction(<<~RUBY)
      do_something(foo: bar, baz: qux, **options1, **options2)
    RUBY
  end

  it 'registers an offense when using double splat hash braces with `merge` method chain' do
    expect_offense(<<~RUBY)
      do_something(**{foo: bar, baz: qux}.merge(options1, options2).merge(options3))
                   ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Remove the redundant double splat and braces, use keyword arguments directly.
    RUBY

    expect_correction(<<~RUBY)
      do_something(foo: bar, baz: qux, **options1, **options2, **options3)
    RUBY
  end

  it 'registers an offense when using double splat hash braces with complex `merge` method chain' do
    expect_offense(<<~RUBY)
      do_something(**{foo: bar, baz: qux}.merge(options1, options2)&.merge!(options3))
                   ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Remove the redundant double splat and braces, use keyword arguments directly.
    RUBY

    expect_correction(<<~RUBY)
      do_something(foo: bar, baz: qux, **options1, **options2, **options3)
    RUBY
  end

  it 'preserves a merge inside a keyword argument' do
    expect_offense(<<~RUBY)
      notify(**{base: true}.merge(options: defaults.merge(priority: :high)))
             ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Remove the redundant double splat and braces, use keyword arguments directly.
    RUBY

    expect_correction(<<~RUBY)
      notify(base: true, options: defaults.merge(priority: :high))
    RUBY
  end

  it 'preserves a merge inside the double-splatted hash' do
    expect_offense(<<~RUBY)
      notify(**{options: defaults.merge(overrides)})
             ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Remove the redundant double splat and braces, use keyword arguments directly.
    RUBY

    expect_correction(<<~RUBY)
      notify(options: defaults.merge(overrides))
    RUBY
  end

  it 'preserves a merge passed as an argument to another merge' do
    expect_offense(<<~RUBY)
      foo(**{a: 1}.merge(x.merge(y)))
          ^^^^^^^^^^^^^^^^^^^^^^^^^^ Remove the redundant double splat and braces, use keyword arguments directly.
    RUBY

    expect_correction(<<~RUBY)
      foo(a: 1, **x.merge(y))
    RUBY
  end

  it 'skips empty hashes and preserves double splats in a merge chain' do
    expect_offense(<<~RUBY)
      foo(**{a: 1}.merge(x).merge({}).merge({b: 2, **y}))
          ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Remove the redundant double splat and braces, use keyword arguments directly.
    RUBY

    expect_correction(<<~RUBY)
      foo(a: 1, **x, b: 2, **y)
    RUBY
  end

  it 'does not register an offense for a parenthesized merge' do
    expect_no_offenses(<<~RUBY)
      foo(**({a: 1}.merge(x)))
    RUBY
  end

  it 'does not register an offense for a merge with a block in the chain' do
    expect_no_offenses(<<~RUBY)
      foo(**{a: 1}.merge(b: 2) { 3 }.merge(c))
    RUBY
  end

  it 'does not register an offense when only the merge argument is a keyword hash' do
    expect_no_offenses(<<~RUBY)
      foo(**{'a' => 1}.merge({b: 2}))
    RUBY
  end

  it 'does not register an offense when a merge takes a block pass' do
    expect_no_offenses(<<~RUBY)
      foo(**{a: 1}.merge(x, &blk))
    RUBY
  end

  it 'does not register an offense when a merge takes a splat' do
    expect_no_offenses(<<~RUBY)
      foo(**{a: 1}.merge(*hashes))
    RUBY
  end

  it 'registers an offense when using double splat hash braces inside block' do
    expect_offense(<<~RUBY)
      block do
        do_something(**{foo: bar, baz: qux})
                     ^^^^^^^^^^^^^^^^^^^^^^ Remove the redundant double splat and braces, use keyword arguments directly.
      end
    RUBY

    expect_correction(<<~RUBY)
      block do
        do_something(foo: bar, baz: qux)
      end
    RUBY
  end

  it 'does not register an offense when using keyword arguments' do
    expect_no_offenses(<<~RUBY)
      do_something(foo: bar, baz: qux)
    RUBY
  end

  it 'does not register an offense when using no hash brace' do
    expect_no_offenses(<<~RUBY)
      do_something(**options.merge(foo: bar, baz: qux))
    RUBY
  end

  it 'does not register an offense when method call for no hash braced double splat receiver' do
    expect_no_offenses(<<~RUBY)
      do_something(**options.merge({foo: bar}))
    RUBY
  end

  it 'does not register an offense when safe navigation method call for no hash braced double splat receiver' do
    expect_no_offenses(<<~RUBY)
      do_something(**options&.merge({foo: bar}))
    RUBY
  end

  it 'does not register an offense when method call for parenthesized no hash double splat' do
    expect_no_offenses(<<~RUBY)
      do_something(**(options.merge(foo: bar)))
    RUBY
  end

  it 'does not register an offense when using empty double splat hash braces arguments' do
    expect_no_offenses(<<~RUBY)
      do_something(**{})
    RUBY
  end

  it 'does not register an offense when using empty hash braces arguments' do
    expect_no_offenses(<<~RUBY)
      do_something({})
    RUBY
  end

  it 'does not register an offense when using hash rocket double splat hash braces arguments' do
    expect_no_offenses(<<~RUBY)
      do_something(**{foo => bar})
    RUBY
  end

  it 'does not register an offense when using method call that is not `merge` for double splat hash braces arguments' do
    expect_no_offenses(<<~RUBY)
      do_something(**{foo: bar}.invert)
    RUBY
  end

  it 'does not register an offense when using double splat hash braces with `merge` and method chain' do
    expect_no_offenses(<<~RUBY)
      do_something(**{foo: bar, baz: qux}.merge(options).compact_blank)
    RUBY
  end

  it 'does not register an offense when using hash braces arguments' do
    expect_no_offenses(<<~RUBY)
      do_something({foo: bar, baz: qux})
    RUBY
  end

  it 'does not register an offense when using double splat variable' do
    expect_no_offenses(<<~RUBY)
      do_something(**h)
    RUBY
  end

  it 'does not register an offense when using hash literal' do
    expect_no_offenses(<<~RUBY)
      { a: a }
    RUBY
  end

  it 'does not register an offense when using double splat within block argument containing a hash literal in an array literal' do
    expect_no_offenses(<<~RUBY)
      do_something(**x.do_something { [foo: bar] })
    RUBY
  end

  it 'does not register an offense when using double splat within block argument containing a nested hash literal' do
    expect_no_offenses(<<~RUBY)
      do_something(**x.do_something { {foo: {bar: baz}} })
    RUBY
  end

  it 'does not register an offense when using double splat within numbered block argument containing a nested hash literal' do
    expect_no_offenses(<<~RUBY)
      do_something(**x.do_something { {foo: {bar: _1}} })
    RUBY
  end

  it 'does not register an offense when using double splat with a hash literal enclosed in parenthesized ternary operator' do
    expect_no_offenses(<<~RUBY)
      do_something(**(foo ? {bar: bar} : baz))
    RUBY
  end
end
