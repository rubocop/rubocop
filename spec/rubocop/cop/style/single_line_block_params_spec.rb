# frozen_string_literal: true

RSpec.describe RuboCop::Cop::Style::SingleLineBlockParams, :config do
  let(:cop_config) { { 'Methods' => [{ 'reduce' => %w[a e] }, { 'test' => %w[x y] }] } }

  it 'finds wrong argument names in calls with different syntax' do
    expect_offense(<<~RUBY)
      def m
        [0, 1].reduce { |c, d| c + d }
                        ^^^^^^ Name `reduce` block params `|a, e|`.
        [0, 1].reduce{ |c, d| c + d }
                       ^^^^^^ Name `reduce` block params `|a, e|`.
        [0, 1].reduce(5) { |c, d| c + d }
                           ^^^^^^ Name `reduce` block params `|a, e|`.
        [0, 1].reduce(5){ |c, d| c + d }
                          ^^^^^^ Name `reduce` block params `|a, e|`.
        [0, 1].reduce (5) { |c, d| c + d }
                            ^^^^^^ Name `reduce` block params `|a, e|`.
        [0, 1].reduce(5) { |c, d| c + d }
                           ^^^^^^ Name `reduce` block params `|a, e|`.
        ala.test { |x, z| bala }
                   ^^^^^^ Name `test` block params `|x, y|`.
      end
    RUBY

    expect_correction(<<~RUBY)
      def m
        [0, 1].reduce { |a, e| a + e }
        [0, 1].reduce{ |a, e| a + e }
        [0, 1].reduce(5) { |a, e| a + e }
        [0, 1].reduce(5){ |a, e| a + e }
        [0, 1].reduce (5) { |a, e| a + e }
        [0, 1].reduce(5) { |a, e| a + e }
        ala.test { |x, y| bala }
      end
    RUBY
  end

  it 'renames only references to the block parameters' do
    expect_offense(<<~RUBY)
      def total(sum)
        rows.reduce(sum) { |sum, row| row.children.count { |row| row.active?(sum) } }
                           ^^^^^^^^^^ Name `reduce` block params `|a, e|`.
      end
    RUBY

    expect_correction(<<~RUBY)
      def total(sum)
        rows.reduce(sum) { |a, e| e.children.count { |row| row.active?(a) } }
      end
    RUBY
  end

  it 'preserves keyword names when renaming omitted values', :ruby31 do
    expect_offense(<<~RUBY)
      rows.reduce { |sum, row| publish(sum:, row:) }
                    ^^^^^^^^^^ Name `reduce` block params `|a, e|`.
    RUBY

    expect_correction(<<~RUBY)
      rows.reduce { |a, e| publish(sum: a, row: e) }
    RUBY
  end

  it 'does not autocorrect when an inner parameter would capture a renamed reference' do
    expect_offense(<<~RUBY)
      rows.reduce { |sum, row| row.children.count { |a| a.active?(sum) } }
                    ^^^^^^^^^^ Name `reduce` block params `|a, e|`.
    RUBY

    expect_no_corrections
  end

  it 'does not capture an existing local variable or bare method call' do
    expect_offense(<<~RUBY)
      def total(a)
        rows.reduce { |sum, row| sum + a + row }
                      ^^^^^^^^^^ Name `reduce` block params `|a, e|`.
      end
      rows.reduce { |sum, row| sum + e + row }
                    ^^^^^^^^^^ Name `reduce` block params `|a, e|`.
    RUBY

    expect_no_corrections
  end

  it 'does not introduce capture when two nested blocks prefer the same names' do
    expect_offense(<<~RUBY)
      rows.reduce { |sum, row| row.reduce { |n| n + sum } }
                    ^^^^^^^^^^ Name `reduce` block params `|a, e|`.
                                            ^^^ Name `reduce` block params `|a|`.
    RUBY

    expect_correction(<<~RUBY)
      rows.reduce { |a, e| e.reduce { |n| n + a } }
    RUBY
  end

  it 'renames writes to the parameter along with its reads' do
    expect_offense(<<~RUBY)
      rows.reduce { |sum, row| sum += row }
                    ^^^^^^^^^^ Name `reduce` block params `|a, e|`.
    RUBY

    expect_correction(<<~RUBY)
      rows.reduce { |a, e| a += e }
    RUBY
  end

  it 'does not autocorrect bindings introduced by a pattern', :ruby31 do
    expect_offense(<<~RUBY)
      rows.reduce { |sum, row| row => {sum:}; sum }
                    ^^^^^^^^^^ Name `reduce` block params `|a, e|`.
    RUBY

    expect_no_corrections
  end

  it 'does not rename parameters exposed through a binding' do
    expect_offense(<<~RUBY)
      rows.reduce { |sum, row| binding.local_variable_get(:sum) + row }
                    ^^^^^^^^^^ Name `reduce` block params `|a, e|`.
    RUBY

    expect_no_corrections
  end

  it 'does not collapse repeated ignored parameter names' do
    expect_offense(<<~RUBY)
      rows.reduce { |_, _| _ }
                    ^^^^^^ Name `reduce` block params `|_a, _e|`.
    RUBY

    expect_no_corrections
  end

  it 'does not turn a command with an argument into a local variable' do
    expect_offense(<<~RUBY)
      rows.reduce { |sum, row| a /regexp/ }
                    ^^^^^^^^^^ Name `reduce` block params `|a, e|`.
    RUBY

    expect_no_corrections
  end

  it 'allows calls with proper argument names' do
    expect_no_offenses(<<~RUBY)
      def m
        [0, 1].reduce { |a, e| a + e }
        [0, 1].reduce{ |a, e| a + e }
        [0, 1].reduce(5) { |a, e| a + e }
        [0, 1].reduce(5){ |a, e| a + e }
        [0, 1].reduce (5) { |a, e| a + e }
        [0, 1].reduce(5) { |a, e| a + e }
        ala.test { |x, y| bala }
      end
    RUBY
  end

  it 'does not register an offense when there are more parameters than configured names' do
    expect_no_offenses(<<~RUBY)
      foo.reduce { |b, c, d| b + c }
    RUBY
  end

  it 'allows an unused parameter to have a leading underscore' do
    expect_no_offenses('File.foreach(filename).reduce(0) { |a, _e| a + 1 }')
  end

  it 'finds incorrectly named parameters with leading underscores' do
    expect_offense(<<~RUBY)
      File.foreach(filename).reduce(0) { |_x, _y| }
                                         ^^^^^^^^ Name `reduce` block params `|_a, _e|`.
    RUBY

    expect_correction(<<~RUBY)
      File.foreach(filename).reduce(0) { |_a, _e| }
    RUBY
  end

  it 'ignores do..end blocks' do
    expect_no_offenses(<<~RUBY)
      def m
        [0, 1].reduce do |c, d|
          c + d
        end
      end
    RUBY
  end

  it 'ignores :reduce symbols' do
    expect_no_offenses(<<~RUBY)
      def m
        call_method(:reduce) { |a, b| a + b}
      end
    RUBY
  end

  it 'does not report when destructuring is used' do
    expect_no_offenses(<<~RUBY)
      def m
        test.reduce { |a, (id, _)| a + id}
      end
    RUBY
  end

  it 'does not report if no block arguments are present' do
    expect_no_offenses(<<~RUBY)
      def m
        test.reduce { true }
      end
    RUBY
  end

  it 'reports an offense if the names are partially correct' do
    expect_offense(<<~RUBY)
      test.reduce(x) { |a, b| foo(a, b) }
                       ^^^^^^ Name `reduce` block params `|a, e|`.
    RUBY

    expect_correction(<<~RUBY)
      test.reduce(x) { |a, e| foo(a, e) }
    RUBY
  end

  it 'reports an offense if the names are in reverse order' do
    expect_offense(<<~RUBY)
      test.reduce(x) { |e, a| foo(e, a) }
                       ^^^^^^ Name `reduce` block params `|a, e|`.
    RUBY

    expect_correction(<<~RUBY)
      test.reduce(x) { |a, e| foo(a, e) }
    RUBY
  end

  it 'does not report if the right names are used but not all arguments are given' do
    expect_no_offenses(<<~RUBY)
      test.reduce(x) { |a| foo(a) }
    RUBY
  end

  it 'reports an offense if the arguments names are wrong and not all arguments are given' do
    expect_offense(<<~RUBY)
      test.reduce(x) { |b| foo(b) }
                       ^^^ Name `reduce` block params `|a|`.
    RUBY

    expect_correction(<<~RUBY)
      test.reduce(x) { |a| foo(a) }
    RUBY
  end
end
