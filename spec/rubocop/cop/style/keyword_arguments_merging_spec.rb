# frozen_string_literal: true

RSpec.describe RuboCop::Cop::Style::KeywordArgumentsMerging, :config do
  it 'registers an offense and corrects when using `merge` with keyword arguments' do
    expect_offense(<<~RUBY)
      foo(x, **options.merge(y: 1))
               ^^^^^^^^^^^^^^^^^^^ Provide additional arguments directly rather than using `merge`.
    RUBY

    expect_correction(<<~RUBY)
      foo(x, **options, y: 1)
    RUBY
  end

  it 'registers an offense and corrects when using `merge` with non-keyword arguments' do
    expect_offense(<<~RUBY)
      foo(x, **options.merge(other_options))
               ^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Provide additional arguments directly rather than using `merge`.
    RUBY

    expect_correction(<<~RUBY)
      foo(x, **options, **other_options)
    RUBY
  end

  it 'registers an offense and corrects when using `merge` with keyword and non-keyword arguments' do
    expect_offense(<<~RUBY)
      foo(x, **options.merge(y: 1, **other_options, z: 2))
               ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Provide additional arguments directly rather than using `merge`.
    RUBY

    expect_correction(<<~RUBY)
      foo(x, **options, y: 1, **other_options, z: 2)
    RUBY
  end

  it 'registers an offense and corrects when using `merge` with hash with braces' do
    expect_offense(<<~RUBY)
      foo(x, **options.merge({ y: 1 }))
               ^^^^^^^^^^^^^^^^^^^^^^^ Provide additional arguments directly rather than using `merge`.
    RUBY

    expect_correction(<<~RUBY)
      foo(x, **options,  y: 1 )
    RUBY
  end

  it 'registers an offense and corrects when using `merge` with complex argument' do
    expect_offense(<<~RUBY)
      foo(x, **options.merge(other_options, y: 1, **yet_another_options))
               ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Provide additional arguments directly rather than using `merge`.
    RUBY

    expect_correction(<<~RUBY)
      foo(x, **options, **other_options, y: 1, **yet_another_options)
    RUBY
  end

  it 'registers an offense and corrects when using `merge` with multiple hash arguments' do
    expect_offense(<<~RUBY)
      foo(x, **options.merge(other_options, yet_another_options))
               ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Provide additional arguments directly rather than using `merge`.
    RUBY

    expect_correction(<<~RUBY)
      foo(x, **options, **other_options, **yet_another_options)
    RUBY
  end

  it 'registers an offense and corrects when using a chain of `merge`s' do
    expect_offense(<<~RUBY)
      foo(x, **options.merge(other_options).merge(more_options))
               ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Provide additional arguments directly rather than using `merge`.
    RUBY

    expect_correction(<<~RUBY)
      foo(x, **options, **other_options, **more_options)
    RUBY
  end

  it 'does not register an offense when not using `merge`' do
    expect_no_offenses(<<~RUBY)
      foo(x, **options)
    RUBY
  end

  it 'does not register an offense when using `merge!`' do
    expect_no_offenses(<<~RUBY)
      foo(x, **options.merge!(other_options))
    RUBY
  end

  it 'does not register an offense when `merge` has a block-pass argument' do
    expect_no_offenses(<<~RUBY)
      foo(**opts.merge(other, &my_proc))
    RUBY
  end

  it 'does not register an offense when `merge` has no receiver' do
    expect_no_offenses(<<~RUBY)
      foo(x, **merge(y: 1))
    RUBY
  end

  it 'does not register an offense when `merge` has no arguments' do
    expect_no_offenses(<<~RUBY)
      foo(x, **options.merge)
    RUBY
  end

  it 'does not register an offense when `merge` has empty parentheses' do
    expect_no_offenses(<<~RUBY)
      foo(x, **options.merge())
    RUBY
  end

  it 'does not register an offense when `merge` has a splat argument' do
    expect_no_offenses(<<~RUBY)
      foo(x, **options.merge(*other))
    RUBY
  end

  it 'does not register an offense when `merge` has forwarded arguments', :ruby27 do
    expect_no_offenses(<<~RUBY)
      def bar(...)
        foo(x, **options.merge(...))
      end
    RUBY
  end

  it 'registers an offense and corrects when `merge` has an empty hash argument' do
    expect_offense(<<~RUBY)
      foo **options.merge({})
            ^^^^^^^^^^^^^^^^^ Provide additional arguments directly rather than using `merge`.
    RUBY

    expect_correction(<<~RUBY)
      foo **options
    RUBY
  end

  it 'registers an offense and corrects when `merge` has an empty hash alongside other arguments' do
    expect_offense(<<~RUBY)
      foo(**options.merge({}, a: 1))
            ^^^^^^^^^^^^^^^^^^^^^^^ Provide additional arguments directly rather than using `merge`.
    RUBY

    expect_correction(<<~RUBY)
      foo(**options, a: 1)
    RUBY
  end

  it 'registers an offense but does not autocorrect when `merge` contains a heredoc argument' do
    expect_offense(<<~RUBY)
      foo(**options.merge(
            ^^^^^^^^^^^^^^ Provide additional arguments directly rather than using `merge`.
        a: <<~TXT
          hi
        TXT
      ))
    RUBY

    expect_no_corrections
  end

  it 'registers an offense and corrects when a positional hash contains a double splat' do
    expect_offense(<<~RUBY)
      foo({ **payload }, **defaults.merge(overrides))
                           ^^^^^^^^^^^^^^^^^^^^^^^^^ Provide additional arguments directly rather than using `merge`.
    RUBY

    expect_correction(<<~RUBY)
      foo({ **payload }, **defaults, **overrides)
    RUBY
  end
end
