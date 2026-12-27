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

    describe 'Regexp constructors' do
      # Ruby 4.1's Regexp instances are frozen.
      #
      # https://bugs.ruby-lang.org/issues/8948
      context 'Ruby 4.1 or higher', :ruby41 do
        it_behaves_like 'immutable objects', 'Regexp.new("x")'
        it_behaves_like 'immutable objects', 'Regexp.new("x", Regexp::IGNORECASE)'
        it_behaves_like 'immutable objects', 'Regexp.new("x", Regexp::IGNORECASE, "n")'
        it_behaves_like 'immutable objects', 'Regexp.new("x", timeout: 1)'
        it_behaves_like 'immutable objects', 'Regexp.new(/x/)'
        it_behaves_like 'immutable objects', 'Regexp.compile("x")'
        it_behaves_like 'immutable objects', 'Regexp.compile("x", Regexp::IGNORECASE, timeout: 1)'
        it_behaves_like 'immutable objects', '::Regexp.new("x")'
        it_behaves_like 'immutable objects', '(Regexp.new("x"))'
      end

      context 'Ruby 4.0 or lower', :ruby40 do
        it_behaves_like 'mutable objects', 'Regexp.new("x")'
        it_behaves_like 'mutable objects', 'Regexp.new("x", Regexp::IGNORECASE)'
        it_behaves_like 'mutable objects', 'Regexp.compile("x")'
      end

      context 'Ruby 3.4 or lower', :ruby34 do
        it_behaves_like 'mutable objects', 'Regexp.new("x")'
        it_behaves_like 'mutable objects', '::Regexp.compile("x")'
      end

      it 'allows a Regexp constructor without freeze' do
        expect_no_offenses('CONST = Regexp.new("x")')
      end

      it 'allows .freeze on a variable holding a regexp' do
        expect_no_offenses('CONST = some_var.freeze')
      end
    end
  end
end
