# frozen_string_literal: true

RSpec.describe RuboCop::Cop::Style::ArrayFirstLast, :config do
  it 'registers an offense when using `[0]`' do
    expect_offense(<<~RUBY)
      arr[0]
         ^^^ Use `first`.
    RUBY

    expect_correction(<<~RUBY)
      arr.first
    RUBY
  end

  it 'registers an offense when using `[-1]`' do
    expect_offense(<<~RUBY)
      arr[-1]
         ^^^^ Use `last`.
    RUBY

    expect_correction(<<~RUBY)
      arr.last
    RUBY
  end

  it 'registers an offense without correcting brackets containing a heredoc body' do
    expect_offense(<<~RUBY)
      foo(<<~TEXT, arr[
                      ^ Use `first`.
        text
      TEXT
        0])
    RUBY

    expect_no_corrections
  end

  it 'registers an offense without correcting a safe-navigation call containing a comment' do
    expect_offense(<<~RUBY)
      arr&.[](
           ^^^ Use `last`.
        # Return the last element.
        -1
      )
    RUBY

    expect_no_corrections
  end

  it 'corrects multiline brackets containing only the index and whitespace' do
    expect_offense(<<~RUBY)
      arr[
         ^ Use `first`.
        0
      ]
    RUBY

    expect_correction(<<~RUBY)
      arr.first
    RUBY
  end

  it 'does not register an offense when using `[1]`' do
    expect_no_offenses(<<~RUBY)
      arr[1]
    RUBY
  end

  it 'does not register an offense when using `[index]`' do
    expect_no_offenses(<<~RUBY)
      arr[index]
    RUBY
  end

  it 'does not register an offense when using `[0]=`' do
    expect_no_offenses(<<~RUBY)
      arr[0] = 1
    RUBY
  end

  it 'does not register an offense when using `first`' do
    expect_no_offenses(<<~RUBY)
      arr.first
    RUBY
  end

  it 'does not register an offense when using `last`' do
    expect_no_offenses(<<~RUBY)
      arr.last
    RUBY
  end

  it 'does not register an offense when using `[0][0]`' do
    expect_no_offenses(<<~RUBY)
      arr[0][-1]
    RUBY
  end

  it 'registers an offense when using `arr.[](0)`' do
    expect_offense(<<~RUBY)
      arr.[](0)
          ^^^^^ Use `first`.
    RUBY

    expect_correction(<<~RUBY)
      arr.first
    RUBY
  end

  it 'registers an offense when using `arr&.[](0)`' do
    expect_offense(<<~RUBY)
      arr&.[](0)
           ^^^^^ Use `first`.
    RUBY

    expect_correction(<<~RUBY)
      arr&.first
    RUBY
  end

  it 'registers an offense when using `arr.[] 0`' do
    expect_offense(<<~RUBY)
      arr.[] 0
          ^^^^ Use `first`.
    RUBY

    expect_correction(<<~RUBY)
      arr.first
    RUBY
  end

  it 'registers an offense when using `arr&.[] 0`' do
    expect_offense(<<~RUBY)
      arr&.[] 0
           ^^^^ Use `first`.
    RUBY

    expect_correction(<<~RUBY)
      arr&.first
    RUBY
  end

  it 'registers an offense when using `arr.[](-1)`' do
    expect_offense(<<~RUBY)
      arr.[](-1)
          ^^^^^^ Use `last`.
    RUBY

    expect_correction(<<~RUBY)
      arr.last
    RUBY
  end

  it 'registers an offense when using `arr&.[](-1)`' do
    expect_offense(<<~RUBY)
      arr&.[](-1)
           ^^^^^^ Use `last`.
    RUBY

    expect_correction(<<~RUBY)
      arr&.last
    RUBY
  end

  it 'registers an offense when using `arr.[] -1`' do
    expect_offense(<<~RUBY)
      arr.[] -1
          ^^^^^ Use `last`.
    RUBY

    expect_correction(<<~RUBY)
      arr.last
    RUBY
  end

  it 'registers an offense when using `arr&.[] -1`' do
    expect_offense(<<~RUBY)
      arr&.[] -1
           ^^^^^ Use `last`.
    RUBY

    expect_correction(<<~RUBY)
      arr&.last
    RUBY
  end

  # `arr.first`/`arr.last` have no setter, so rewriting a compound-assignment
  # target would raise `NoMethodError` at runtime.
  it 'does not register an offense when `arr[0]` is an op-assignment target' do
    expect_no_offenses(<<~RUBY)
      arr[0] += 1
      arr[-1] -= 1
    RUBY
  end

  it 'does not register an offense when `arr[0]` is an or/and-assignment target' do
    expect_no_offenses(<<~RUBY)
      arr[0] ||= 1
      arr[-1] &&= 1
    RUBY
  end
end
