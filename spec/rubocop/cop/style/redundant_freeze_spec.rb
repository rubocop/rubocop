# frozen_string_literal: true

RSpec.describe RuboCop::Cop::Style::RedundantFreeze, :config do
  let(:prefix) { nil }

  shared_examples 'immutable objects' do |o|
    it "registers an offense for frozen #{o}" do
      expect_offense([prefix, <<~RUBY].compact.join("\n"), o: o)
        CONST = %{o}.freeze
                ^{o}^^^^^^^ Do not freeze immutable objects, as freezing them has no effect.
      RUBY

      expect_correction([prefix, <<~RUBY].compact.join("\n"))
        CONST = #{o}
      RUBY
    end
  end

  it 'removes the empty argument list of a redundant freeze call' do
    expect_offense(<<~RUBY)
      publish(:ready.freeze(), target)
              ^^^^^^^^^^^^^^^ Do not freeze immutable objects, as freezing them has no effect.
    RUBY

    expect_correction(<<~RUBY)
      publish(:ready, target)
    RUBY
  end

  it 'removes a freeze call on the next line without separating the following argument' do
    expect_offense(<<~RUBY)
      publish(:ready
              ^^^^^^ Do not freeze immutable objects, as freezing them has no effect.
        .freeze(), target)
    RUBY

    expect_correction(<<~RUBY)
      publish(:ready, target)
    RUBY
  end

  it 'keeps a comment between the receiver and the freeze call' do
    expect_offense(<<~RUBY)
      x = :ready # why
          ^^^^^^^^^^^^ Do not freeze immutable objects, as freezing them has no effect.
        .freeze
    RUBY

    expect_correction(<<~RUBY)
      x = :ready # why
    RUBY
  end

  it 'keeps a comment and the following call when only the freeze call can be removed' do
    expect_offense(<<~RUBY)
      x = :ready # why
          ^^^^^^^^^^^^ Do not freeze immutable objects, as freezing them has no effect.
        .freeze().to_s
    RUBY

    expect_correction(<<~RUBY)
      x = :ready # why
        .to_s
    RUBY
  end

  it 'does not separate a chained call from its receiver' do
    expect_offense(<<~RUBY)
      x = 1
          ^ Do not freeze immutable objects, as freezing them has no effect.
        .freeze
        .to_s
    RUBY

    expect_correction(<<~RUBY)
      x = 1
        .to_s
    RUBY
  end

  it 'does not strand an argument separator after a comment' do
    expect_offense(<<~RUBY)
      publish(:ready # why
              ^^^^^^^^^^^^ Do not freeze immutable objects, as freezing them has no effect.
        .freeze(), target)
    RUBY

    expect_no_corrections
  end

  it 'does not remove a comment inside the parentheses' do
    expect_offense(<<~RUBY)
      :ready.freeze( # Keep this note.
      ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Do not freeze immutable objects, as freezing them has no effect.
      )
    RUBY

    expect_no_corrections
  end

  it 'does not remove a heredoc body inside the parentheses' do
    expect_offense(<<~RUBY)
      publish(<<~TEXT, :ready.freeze(
                       ^^^^^^^^^^^^^^ Do not freeze immutable objects, as freezing them has no effect.
        ready
      TEXT
      ))
    RUBY

    expect_no_corrections
  end

  it 'does not register an offense for a call with arguments' do
    expect_no_offenses(<<~RUBY)
      record.size.freeze(option)
    RUBY
  end

  it 'does not move a block to the receiver' do
    expect_offense(<<~RUBY)
      records.count.freeze() { |item| item.ready? }
      ^^^^^^^^^^^^^^^^^^^^^^ Do not freeze immutable objects, as freezing them has no effect.
    RUBY

    expect_no_corrections
  end

  it_behaves_like 'immutable objects', '1'
  it_behaves_like 'immutable objects', '1.5'
  it_behaves_like 'immutable objects', ':sym'
  it_behaves_like 'immutable objects', ':""'
  it_behaves_like 'immutable objects', "'foo'.count"
  it_behaves_like 'immutable objects', '(1 + 2)'
  it_behaves_like 'immutable objects', '(2 * 3 + 4)'
  it_behaves_like 'immutable objects', '((1 + 2) * 3)'
  it_behaves_like 'immutable objects', '(2 > 1)'
  it_behaves_like 'immutable objects', "('a' > 'b')"
  it_behaves_like 'immutable objects', '(a > b)'
  it_behaves_like 'immutable objects', '[1, 2, 3].size'
  it_behaves_like 'immutable objects', '[1, 2, 3].count { |x| bar?(x) }'
  it_behaves_like 'immutable objects', '[1, 2, 3].count { bar?(_1) }'

  shared_examples 'mutable objects' do |o|
    it "allows #{o} with freeze" do
      source = [prefix, "CONST = #{o}.freeze"].compact.join("\n")
      expect_no_offenses(source)
    end
  end

  it_behaves_like 'mutable objects', '[1, 2, 3]'
  it_behaves_like 'mutable objects', '{ a: 1, b: 2 }'
  it_behaves_like 'mutable objects', "'str'"
  it_behaves_like 'mutable objects', '"top#{1 + 2}"'
  it_behaves_like 'mutable objects', '"top#@foo"'
  it_behaves_like 'mutable objects', '"top#@@foo"'
  it_behaves_like 'mutable objects', '"top#$foo"'
  it_behaves_like 'mutable objects', "('a' + 'b')"
  it_behaves_like 'mutable objects', "('a' * 20)"
  it_behaves_like 'mutable objects', '(a + b)'
  it_behaves_like 'mutable objects', '([42] * 42)'
  it_behaves_like 'mutable objects', '(SEP * 80)'
  it_behaves_like 'mutable objects', '(list * 2)'
  it_behaves_like 'mutable objects', '(Time.at(0) + 1)'
  it_behaves_like 'mutable objects', '(foo.bar * 2 + 1)'
  it_behaves_like 'mutable objects', "ENV['foo']"
  it_behaves_like 'mutable objects', "::ENV['foo']"

  it 'allows .freeze on method call' do
    expect_no_offenses('TOP_TEST = Something.new.freeze')
  end

  context 'when `AllCops/StringLiteralsFrozenByDefault: true`' do
    let(:config) do
      RuboCop::Config.new('AllCops' => { 'StringLiteralsFrozenByDefault' => true })
    end

    context 'when the frozen string literal comment is missing' do
      it_behaves_like 'immutable objects', '""'
    end

    context 'when the frozen string literal comment is true' do
      let(:prefix) { '# frozen_string_literal: true' }

      it_behaves_like 'immutable objects', '""'
    end

    context 'when the frozen string literal comment is false' do
      let(:prefix) { '# frozen_string_literal: false' }

      it_behaves_like 'mutable objects', '""'
    end
  end

  context 'when `AllCops/StringLiteralsFrozenByDefault: false`' do
    let(:config) do
      RuboCop::Config.new('AllCops' => { 'StringLiteralsFrozenByDefault' => false })
    end

    context 'when the frozen string literal comment is missing' do
      it_behaves_like 'mutable objects', '""'
    end

    context 'when the frozen string literal comment is true' do
      let(:prefix) { '# frozen_string_literal: true' }

      it_behaves_like 'immutable objects', '""'
    end

    context 'when the frozen string literal comment is false' do
      let(:prefix) { '# frozen_string_literal: false' }

      it_behaves_like 'mutable objects', '""'
    end
  end

  context 'when the receiver is a string literal' do
    # TODO : It is not yet decided when frozen string will be the default.
    # It has been abandoned in the Ruby 3.0 period, but may default in
    # the long run. So these tests are left with a provisional value of 5.0.
    if RuboCop::TargetRuby.supported_versions.include?(5.0)
      context 'when the target ruby version >= 5.0' do
        let(:ruby_version) { 5.0 }

        context 'when the frozen string literal comment is missing' do
          it_behaves_like 'immutable objects', '"#{a}"'
          it_behaves_like 'immutable objects', '"#@a"'
          it_behaves_like 'immutable objects', '"#@@a"'
          it_behaves_like 'immutable objects', '"#$a"'
        end

        context 'when the frozen string literal comment is true' do
          let(:prefix) { '# frozen_string_literal: true' }

          it_behaves_like 'immutable objects', '"#{a}"'
          it_behaves_like 'immutable objects', '"#@a"'
          it_behaves_like 'immutable objects', '"#@@a"'
          it_behaves_like 'immutable objects', '"#$a"'
        end

        context 'when the frozen string literal comment is false' do
          let(:prefix) { '# frozen_string_literal: false' }

          it_behaves_like 'immutable objects', '"#{a}"'
          it_behaves_like 'immutable objects', '"#@a"'
          it_behaves_like 'immutable objects', '"#@@a"'
          it_behaves_like 'immutable objects', '"#$a"'
        end
      end
    end

    context 'Ruby 3.0 or higher', :ruby30 do
      context 'when the frozen string literal comment is missing' do
        it_behaves_like 'mutable objects', '"#{a}"'
        it_behaves_like 'mutable objects', '"#@a"'
        it_behaves_like 'mutable objects', '"#@@a"'
        it_behaves_like 'mutable objects', '"#$a"'
      end

      context 'when the frozen string literal comment is true' do
        let(:prefix) { '# frozen_string_literal: true' }

        it_behaves_like 'mutable objects', '"#{a}"'
        it_behaves_like 'mutable objects', '"#@a"'
        it_behaves_like 'mutable objects', '"#@@a"'
        it_behaves_like 'mutable objects', '"#$a"'
      end

      context 'when the frozen string literal comment is false' do
        let(:prefix) { '# frozen_string_literal: false' }

        it_behaves_like 'mutable objects', '"#{a}"'
        it_behaves_like 'mutable objects', '"#@a"'
        it_behaves_like 'mutable objects', '"#@@a"'
        it_behaves_like 'mutable objects', '"#$a"'
      end
    end

    context 'Ruby 2.7 or lower', :ruby27, unsupported_on: :prism do
      context 'when the frozen string literal comment is missing' do
        it_behaves_like 'mutable objects', '"#{a}"'
        it_behaves_like 'mutable objects', '"#@a"'
        it_behaves_like 'mutable objects', '"#@@a"'
        it_behaves_like 'mutable objects', '"#$a"'
      end

      context 'when the frozen string literal comment is true' do
        let(:prefix) { '# frozen_string_literal: true' }

        it_behaves_like 'immutable objects', '"#{a}"'
        it_behaves_like 'immutable objects', '"#@a"'
        it_behaves_like 'immutable objects', '"#@@a"'
        it_behaves_like 'immutable objects', '"#$a"'
      end

      context 'when the frozen string literal comment is false' do
        let(:prefix) { '# frozen_string_literal: false' }

        it_behaves_like 'mutable objects', '"#{a}"'
        it_behaves_like 'mutable objects', '"#@a"'
        it_behaves_like 'mutable objects', '"#@@a"'
        it_behaves_like 'mutable objects', '"#$a"'
      end
    end

    describe 'Regexp and Range literals' do
      # Ruby 3.0's Regexp and Range literals are frozen.
      #
      # https://bugs.ruby-lang.org/issues/15504
      # https://bugs.ruby-lang.org/issues/16377
      context 'Ruby 3.0 or higher', :ruby30 do
        it_behaves_like 'immutable objects', '/./'
        it_behaves_like 'immutable objects', '(1..5)'
        it_behaves_like 'immutable objects', '(1...5)'
      end

      context 'Ruby 2.7 or lower', :ruby27, unsupported_on: :prism do
        it_behaves_like 'mutable objects', '/./'
        it_behaves_like 'mutable objects', '(1..5)'
        it_behaves_like 'mutable objects', '(1...5)'
      end
    end
  end
end
