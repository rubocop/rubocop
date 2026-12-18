# frozen_string_literal: true

RSpec.describe RuboCop::Cop::Style::RedundantFetchBlock, :config do
  context 'with SafeForConstants: true' do
    let(:config) do
      RuboCop::Config.new('Style/RedundantFetchBlock' => { 'SafeForConstants' => true })
    end

    it 'registers an offense and corrects when using `#fetch` with Integer in the block' do
      expect_offense(<<~RUBY)
        hash.fetch(:key) { 5 }
             ^^^^^^^^^^^^^^^^^ Use `fetch(:key, 5)` instead of `fetch(:key) { 5 }`.
      RUBY

      expect_correction(<<~RUBY)
        hash.fetch(:key, 5)
      RUBY
    end

    it 'registers an offense and corrects when using `&.fetch` with Integer in the block' do
      expect_offense(<<~RUBY)
        hash&.fetch(:key) { 5 }
              ^^^^^^^^^^^^^^^^^ Use `fetch(:key, 5)` instead of `fetch(:key) { 5 }`.
      RUBY

      expect_correction(<<~RUBY)
        hash&.fetch(:key, 5)
      RUBY
    end

    it 'registers an offense and corrects when using `#fetch` with Float in the block' do
      expect_offense(<<~RUBY)
        hash.fetch(:key) { 2.5 }
             ^^^^^^^^^^^^^^^^^^^ Use `fetch(:key, 2.5)` instead of `fetch(:key) { 2.5 }`.
      RUBY

      expect_correction(<<~RUBY)
        hash.fetch(:key, 2.5)
      RUBY
    end

    it 'registers an offense and corrects when using `#fetch` with Symbol in the block' do
      expect_offense(<<~RUBY)
        hash.fetch(:key) { :value }
             ^^^^^^^^^^^^^^^^^^^^^^ Use `fetch(:key, :value)` instead of `fetch(:key) { :value }`.
      RUBY

      expect_correction(<<~RUBY)
        hash.fetch(:key, :value)
      RUBY
    end

    it 'registers an offense and corrects when using `#fetch` with Rational in the block' do
      expect_offense(<<~RUBY)
        hash.fetch(:key) { 2.0r }
             ^^^^^^^^^^^^^^^^^^^^ Use `fetch(:key, 2.0r)` instead of `fetch(:key) { 2.0r }`.
      RUBY

      expect_correction(<<~RUBY)
        hash.fetch(:key, 2.0r)
      RUBY
    end

    it 'registers an offense and corrects when using `#fetch` with Complex in the block' do
      expect_offense(<<~RUBY)
        hash.fetch(:key) { 1i }
             ^^^^^^^^^^^^^^^^^^ Use `fetch(:key, 1i)` instead of `fetch(:key) { 1i }`.
      RUBY

      expect_correction(<<~RUBY)
        hash.fetch(:key, 1i)
      RUBY
    end

    it 'registers an offense and corrects when using `#fetch` with empty block' do
      expect_offense(<<~RUBY)
        hash.fetch(:key) {}
             ^^^^^^^^^^^^^^ Use `fetch(:key, nil)` instead of `fetch(:key) {}`.
      RUBY

      expect_correction(<<~RUBY)
        hash.fetch(:key, nil)
      RUBY
    end

    it 'registers an offense and corrects when using `#fetch` with constant in the block' do
      expect_offense(<<~RUBY)
        hash.fetch(:key) { CONSTANT }
             ^^^^^^^^^^^^^^^^^^^^^^^^ Use `fetch(:key, CONSTANT)` instead of `fetch(:key) { CONSTANT }`.
      RUBY

      expect_correction(<<~RUBY)
        hash.fetch(:key, CONSTANT)
      RUBY
    end

    it 'registers an offense and corrects when using `#fetch` with String in the block and strings are frozen' do
      expect_offense(<<~RUBY)
        # frozen_string_literal: true
        hash.fetch(:key) { 'value' }
             ^^^^^^^^^^^^^^^^^^^^^^^ Use `fetch(:key, 'value')` instead of `fetch(:key) { 'value' }`.
      RUBY

      expect_correction(<<~RUBY)
        # frozen_string_literal: true
        hash.fetch(:key, 'value')
      RUBY
    end

    it 'does not correct when the heredoc ends inside the block' do
      expect_offense(<<~RUBY)
        # frozen_string_literal: true

        messages.fetch(:intro) do
                 ^^^^^^^^^^^^^^^^ Use `fetch(:intro, <<~TEXT)` instead of `fetch(:intro) { <<~TEXT }`.
          <<~TEXT
            Welcome!
          TEXT
        end
      RUBY

      expect_no_corrections
    end

    it 'does not remove the heredoc of a preceding argument when replacing the block' do
      expect_offense(<<~RUBY)
        publish(<<~TEXT, messages.fetch(:intro) do
                                  ^^^^^^^^^^^^^^^^ Use `fetch(:intro, :hello)` instead of `fetch(:intro) { :hello }`.
          For the caller.
        TEXT
          :hello
        end)
      RUBY

      expect_no_corrections
    end

    it 'registers an offense when the heredoc ends after the block' do
      expect_offense(<<~RUBY)
        # frozen_string_literal: true

        messages.fetch(:intro) { <<~TEXT }
                 ^^^^^^^^^^^^^^^^^^^^^^^^^ Use `fetch(:intro, <<~TEXT)` instead of `fetch(:intro) { <<~TEXT }`.
          Welcome!
        TEXT
      RUBY

      expect_correction(<<~RUBY)
        # frozen_string_literal: true

        messages.fetch(:intro, <<~TEXT)
          Welcome!
        TEXT
      RUBY
    end

    it 'does not register an offense when using `#fetch` with String in the block and strings are not frozen' do
      expect_no_offenses(<<~RUBY)
        hash.fetch(:key) { 'value' }
      RUBY
    end

    it 'does not register an offense when using `#fetch` with argument fallback' do
      expect_no_offenses(<<~RUBY)
        hash.fetch(:key, :value)
      RUBY
    end

    it 'does not register an offense when using `#fetch` with interpolated Symbol in the block' do
      expect_no_offenses('hash.fetch(:key) { :"value_#{value}" }')
    end

    it 'does not register an offense when using `#fetch` with an argument in the block' do
      expect_no_offenses('hash.fetch(:key) { |k| "missing-#{k}" }')
    end

    it 'does not register an offense when using `#fetch` with `Rails.cache`' do
      expect_no_offenses(<<~RUBY)
        Rails.cache.fetch(:key) { :value }
      RUBY
    end

    it 'does not register an offense when using `#fetch` with a splatted argument' do
      expect_no_offenses(<<~RUBY)
        hash.fetch(*args) { 5 }
      RUBY
    end

    it 'does not register an offense when using `&.fetch` with a splatted argument' do
      expect_no_offenses(<<~RUBY)
        hash&.fetch(*args) { 5 }
      RUBY
    end

    it 'does not register an offense when using `#fetch` with a double splatted argument' do
      expect_no_offenses(<<~RUBY)
        hash.fetch(**options) { 5 }
      RUBY
    end

    it 'does not register an offense when using `#fetch` with keyword arguments' do
      expect_no_offenses(<<~RUBY)
        hash.fetch(key: :value) { 5 }
      RUBY
    end

    it 'does not register an offense when using `#fetch` with an anonymous rest argument', :ruby32 do
      expect_no_offenses(<<~RUBY)
        def m(hash, *)
          hash.fetch(*) { 5 }
        end
      RUBY
    end

    it 'does not register an offense when using `#fetch` with an anonymous keyword rest argument', :ruby32 do
      expect_no_offenses(<<~RUBY)
        def m(hash, **)
          hash.fetch(**) { 5 }
        end
      RUBY
    end

    it 'registers an offense and corrects when using `#fetch` with a braced Hash argument' do
      expect_offense(<<~RUBY)
        hash.fetch({ key: :value }) { 5 }
             ^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use `fetch({ key: :value }, 5)` instead of `fetch({ key: :value }) { 5 }`.
      RUBY

      expect_correction(<<~RUBY)
        hash.fetch({ key: :value }, 5)
      RUBY
    end
  end

  context 'with SafeForConstants: false' do
    let(:config) do
      RuboCop::Config.new('Style/RedundantFetchBlock' => { 'SafeForConstants' => false })
    end

    it 'does not register an offense when using `#fetch` with constant in the block' do
      expect_no_offenses(<<~RUBY)
        hash.fetch(:key) { CONSTANT }
      RUBY
    end
  end
end
