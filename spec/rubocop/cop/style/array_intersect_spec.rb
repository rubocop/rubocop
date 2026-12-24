# frozen_string_literal: true

RSpec.describe RuboCop::Cop::Style::ArrayIntersect, :config do
  context 'when TargetRubyVersion <= 3.0', :ruby30, unsupported_on: :prism do
    it 'does not register an offense when using `(array1 & array2).any?`' do
      expect_no_offenses(<<~RUBY)
        (array1 & array2).any?
      RUBY
    end

    it 'does not register an offense when using `array1.any? { |e| array2.member?(e) }`' do
      expect_no_offenses(<<~RUBY)
        array1.any? { |e| array2.member?(e) }
      RUBY
    end

    it 'does not register an offense when using `array1.none? { |e| array2.member?(e) }`' do
      expect_no_offenses(<<~RUBY)
        array1.none? { |e| array2.member?(e) }
      RUBY
    end
  end

  context 'when TargetRubyVersion >= 3.1', :ruby31 do
    context 'with Array#&' do
      it 'registers an offense when using `(array1 & array2).any?`' do
        expect_offense(<<~RUBY)
          (array1 & array2).any?
          ^^^^^^^^^^^^^^^^^^^^^^ Use `array1.intersect?(array2)` instead of `(array1 & array2).any?`.
        RUBY

        expect_correction(<<~RUBY)
          array1.intersect?(array2)
        RUBY
      end

      it 'registers an offense when using `(customer_country_codes & SUPPORTED_COUNTRIES).empty?`' do
        expect_offense(<<~RUBY)
          (customer_country_codes & SUPPORTED_COUNTRIES).empty?
          ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use `!customer_country_codes.intersect?(SUPPORTED_COUNTRIES)` instead of `(customer_country_codes & SUPPORTED_COUNTRIES).empty?`.
        RUBY

        expect_correction(<<~RUBY)
          !customer_country_codes.intersect?(SUPPORTED_COUNTRIES)
        RUBY
      end

      it 'registers an offense when using `none?`' do
        expect_offense(<<~RUBY)
          (a & b).none?
          ^^^^^^^^^^^^^ Use `!a.intersect?(b)` instead of `(a & b).none?`.
        RUBY

        expect_correction(<<~RUBY)
          !a.intersect?(b)
        RUBY
      end

      it 'does not register an offense when using `(array1 & array2).any?` with block' do
        expect_no_offenses(<<~RUBY)
          (array1 & array2).any? { |x| false }
        RUBY
      end

      it 'does not register an offense when using `(array1 & array2).any?` with symbol block' do
        expect_no_offenses(<<~RUBY)
          (array1 & array2).any?(&:block)
        RUBY
      end

      it 'does not register an offense when using `(array1 & array2).any?` with numbered block' do
        expect_no_offenses(<<~RUBY)
          (array1 & array2).any? { do_something(_1) }
        RUBY
      end

      it 'does not register an offense when using `([1, 2, 3] & [4, 5, 6]).present?`' do
        expect_no_offenses(<<~RUBY)
          ([1, 2, 3] & [4, 5, 6]).present?
        RUBY
      end

      it 'does not register an offense when using `([1, 2, 3] & [4, 5, 6]).blank?`' do
        expect_no_offenses(<<~RUBY)
          ([1, 2, 3] & [4, 5, 6]).blank?
        RUBY
      end

      described_class::ARRAY_SIZE_METHODS.each do |method|
        it "registers an offense when using `.#{method} > 0`" do
          expect_offense(<<~RUBY, method: method)
            (a & b).#{method} > 0
            ^^^^^^^^^{method}^^^^ Use `a.intersect?(b)` instead of `(a & b).#{method} > 0`.
          RUBY

          expect_correction(<<~RUBY)
            a.intersect?(b)
          RUBY
        end

        it "registers an offense when using `.#{method} == 0`" do
          expect_offense(<<~RUBY, method: method)
            (a & b).#{method} == 0
            ^^^^^^^^^{method}^^^^^ Use `!a.intersect?(b)` instead of `(a & b).#{method} == 0`.
          RUBY

          expect_correction(<<~RUBY)
            !a.intersect?(b)
          RUBY
        end

        it "registers an offense when using `.#{method} != 0`" do
          expect_offense(<<~RUBY, method: method)
            (a & b).#{method} != 0
            ^^^^^^^^^{method}^^^^^ Use `a.intersect?(b)` instead of `(a & b).#{method} != 0`.
          RUBY

          expect_correction(<<~RUBY)
            a.intersect?(b)
          RUBY
        end

        it "registers an offense when using `.#{method}.zero?`" do
          expect_offense(<<~RUBY, method: method)
            (a & b).#{method}.zero?
            ^^^^^^^^^{method}^^^^^^ Use `!a.intersect?(b)` instead of `(a & b).#{method}.zero?`.
          RUBY

          expect_correction(<<~RUBY)
            !a.intersect?(b)
          RUBY
        end

        it "registers an offense when using `.#{method}.positive?`" do
          expect_offense(<<~RUBY, method: method)
            (a & b).#{method}.positive?
            ^^^^^^^^^{method}^^^^^^^^^^ Use `a.intersect?(b)` instead of `(a & b).#{method}.positive?`.
          RUBY

          expect_correction(<<~RUBY)
            a.intersect?(b)
          RUBY
        end

        it "does not register an offense when using `.#{method} > 1`" do
          expect_no_offenses(<<~RUBY)
            (a & b).#{method} > 1
          RUBY
        end

        it "does not register an offense when using `.#{method} == 1`" do
          expect_no_offenses(<<~RUBY)
            (a & b).#{method} == 1
          RUBY
        end
      end
    end

    context 'with Array#intersection' do
      it 'corrects the intersection when the heredoc body follows the predicate' do
        expect_offense(<<~RUBY)
          lookup(<<~TEXT).intersection(allowed).any?
          ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use `lookup(<<~TEXT).intersect?(allowed)` instead of `lookup(<<~TEXT).intersection(allowed).any?`.
            key
          TEXT
        RUBY

        expect_correction(<<~RUBY)
          lookup(<<~TEXT).intersect?(allowed)
            key
          TEXT
        RUBY
      end

      it 'preserves a heredoc between the receiver and the intersection call' do
        expect_offense(<<~RUBY)
          use(lookup(<<~TEXT)
              ^^^^^^^^^^^^^^^ Use `lookup(<<~TEXT).intersect?(allowed)` instead of [...]
            key
          TEXT
          .intersection(allowed).any?, fallback)
        RUBY

        expect_no_corrections
      end

      it 'registers an offense for `a.intersection(b).any?`' do
        expect_offense(<<~RUBY)
          a.intersection(b).any?
          ^^^^^^^^^^^^^^^^^^^^^^ Use `a.intersect?(b)` instead of `a.intersection(b).any?`.
        RUBY

        expect_correction(<<~RUBY)
          a.intersect?(b)
        RUBY
      end

      it 'registers an offense for `a.intersection(b).none?`' do
        expect_offense(<<~RUBY)
          a.intersection(b).none?
          ^^^^^^^^^^^^^^^^^^^^^^^ Use `!a.intersect?(b)` instead of `a.intersection(b).none?`.
        RUBY

        expect_correction(<<~RUBY)
          !a.intersect?(b)
        RUBY
      end

      it 'registers an offense for `a.intersection(b).empty?`' do
        expect_offense(<<~RUBY)
          a.intersection(b).empty?
          ^^^^^^^^^^^^^^^^^^^^^^^^ Use `!a.intersect?(b)` instead of `a.intersection(b).empty?`.
        RUBY

        expect_correction(<<~RUBY)
          !a.intersect?(b)
        RUBY
      end

      it 'registers an offense when using safe navigation' do
        expect_offense(<<~RUBY)
          a&.intersection(b)&.any?
          ^^^^^^^^^^^^^^^^^^^^^^^^ Use `a&.intersect?(b)` instead of `a&.intersection(b)&.any?`.
        RUBY

        expect_correction(<<~RUBY)
          a&.intersect?(b)
        RUBY
      end

      it 'does not register an offense for `array.intersection` with no arguments' do
        expect_no_offenses(<<~RUBY)
          array1.intersection.any?
        RUBY
      end

      it 'does not register an offense for `array.intersection` with multiple arguments' do
        expect_no_offenses(<<~RUBY)
          array1.intersection(array2, array3).any?
        RUBY
      end

      it 'does not register an offense for `intersection(other).any?` without a receiver' do
        expect_no_offenses(<<~RUBY)
          intersection(other).any?
        RUBY
      end

      described_class::ARRAY_SIZE_METHODS.each do |method|
        it "registers an offense when using `.#{method} > 0`" do
          expect_offense(<<~RUBY, method: method)
            a.intersection(b).#{method} > 0
            ^^^^^^^^^^^^^^^^^^^{method}^^^^ Use `a.intersect?(b)` instead of `a.intersection(b).#{method} > 0`.
          RUBY

          expect_correction(<<~RUBY)
            a.intersect?(b)
          RUBY
        end

        it "registers an offense when using `.#{method} == 0`" do
          expect_offense(<<~RUBY, method: method)
            a.intersection(b).#{method} == 0
            ^^^^^^^^^^^^^^^^^^^{method}^^^^^ Use `!a.intersect?(b)` instead of `a.intersection(b).#{method} == 0`.
          RUBY

          expect_correction(<<~RUBY)
            !a.intersect?(b)
          RUBY
        end

        it "registers an offense when using `.#{method} != 0`" do
          expect_offense(<<~RUBY, method: method)
            a.intersection(b).#{method} != 0
            ^^^^^^^^^^^^^^^^^^^{method}^^^^^ Use `a.intersect?(b)` instead of `a.intersection(b).#{method} != 0`.
          RUBY

          expect_correction(<<~RUBY)
            a.intersect?(b)
          RUBY
        end

        it "registers an offense when using `.#{method}.zero?`" do
          expect_offense(<<~RUBY, method: method)
            a.intersection(b).#{method}.zero?
            ^^^^^^^^^^^^^^^^^^^{method}^^^^^^ Use `!a.intersect?(b)` instead of `a.intersection(b).#{method}.zero?`.
          RUBY

          expect_correction(<<~RUBY)
            !a.intersect?(b)
          RUBY
        end

        it "registers an offense when using `.#{method}.positive?`" do
          expect_offense(<<~RUBY, method: method)
            a.intersection(b).#{method}.positive?
            ^^^^^^^^^^^^^^^^^^^{method}^^^^^^^^^^ Use `a.intersect?(b)` instead of `a.intersection(b).#{method}.positive?`.
          RUBY

          expect_correction(<<~RUBY)
            a.intersect?(b)
          RUBY
        end

        it "registers an offense when using `&.#{method}&.positive?`" do
          expect_offense(<<~RUBY, method: method)
            a&.intersection(b)&.#{method}&.positive?
            ^^^^^^^^^^^^^^^^^^^^^{method}^^^^^^^^^^^ Use `a&.intersect?(b)` instead of `a&.intersection(b)&.#{method}&.positive?`.
          RUBY

          expect_correction(<<~RUBY)
            a&.intersect?(b)
          RUBY
        end

        it "does not register an offense when using `.#{method} > 1`" do
          expect_no_offenses(<<~RUBY)
            a.intersection(b).#{method} > 1
          RUBY
        end

        it "does not register an offense when using `.#{method} == 1`" do
          expect_no_offenses(<<~RUBY)
            a.intersection(b).#{method} == 1
          RUBY
        end

        it "does not register an offense for `intersection(other).#{method}` without a receiver" do
          expect_no_offenses(<<~RUBY)
            intersection(other).#{method} == 0
          RUBY
        end
      end
    end

    context 'with a safe-navigation receiver' do
      it 'still registers an offense for a non-negated predicate' do
        expect_offense(<<~RUBY)
          a&.intersection(b)&.any?
          ^^^^^^^^^^^^^^^^^^^^^^^^ Use `a&.intersect?(b)` instead of `a&.intersection(b)&.any?`.
        RUBY

        expect_correction(<<~RUBY)
          a&.intersect?(b)
        RUBY
      end

      it 'does not register an offense for a negated predicate (the rewrite would flip the `nil` result)' do
        expect_no_offenses(<<~RUBY)
          a&.intersection(b)&.none?
          a&.intersection(b)&.empty?
        RUBY
      end
    end

    context 'with Array#any?' do
      it 'preserves a heredoc in the receiver of member? inside a block' do
        expect_offense(<<~RUBY)
          allowed.any? do |entry|
          ^^^^^^^^^^^^^^^^^^^^^^^ Use `allowed.intersect?(lookup(<<~TEXT))` instead of [...]
            lookup(<<~TEXT).member?(entry)
              key
            TEXT
          end
        RUBY

        expect_no_corrections
      end

      it 'registers an offense when using `array1.any? { |e| array2.member?(e) }`' do
        expect_offense(<<~RUBY)
          array1.any? { |e| array2.member?(e) }
          ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use `array1.intersect?(array2)` instead of `array1.any? { |e| array2.member?(e) }`.
        RUBY

        expect_correction(<<~RUBY)
          array1.intersect?(array2)
        RUBY
      end

      it 'registers an offense when using `array1&.any? { |e| array2.member?(e) }`' do
        expect_offense(<<~RUBY)
          array1&.any? { |e| array2.member?(e) }
          ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use `array1&.intersect?(array2)` instead of `array1&.any? { |e| array2.member?(e) }`.
        RUBY

        expect_correction(<<~RUBY)
          array1&.intersect?(array2)
        RUBY
      end

      it 'registers an offense when using `array1.any? { |e| [1, 2].include?(e) }`' do
        expect_offense(<<~RUBY)
          array1.any? { |e| [1, 2].include?(e) }
          ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use `array1.intersect?([1, 2])` instead of `array1.any? { |e| [1, 2].include?(e) }`.
        RUBY

        expect_correction(<<~RUBY)
          array1.intersect?([1, 2])
        RUBY
      end

      it 'registers an offense when using `array1&.any? { |e| %w[foo bar].include?(e) }`' do
        expect_offense(<<~RUBY)
          array1&.any? { |e| %w[foo bar].include?(e) }
          ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use `array1&.intersect?(%w[foo bar])` instead of `array1&.any? { |e| %w[foo bar].include?(e) }`.
        RUBY

        expect_correction(<<~RUBY)
          array1&.intersect?(%w[foo bar])
        RUBY
      end

      it 'registers an offense when using `array1.any? { [1, 2].include?(_1) }`' do
        expect_offense(<<~RUBY)
          array1.any? { [1, 2].include?(_1) }
          ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use `array1.intersect?([1, 2])` instead of `array1.any? { [1, 2].include?(_1) }`.
        RUBY

        expect_correction(<<~RUBY)
          array1.intersect?([1, 2])
        RUBY
      end

      it 'does not register an offense when using `array1.any? { |e| array2.include?(e) }`' do
        expect_no_offenses(<<~RUBY)
          array1.any? { |e| array2.include?(e) }
        RUBY
      end

      it 'does not register an offense when using `array1.any? { |e| CONST.include?(e) }`' do
        expect_no_offenses(<<~RUBY)
          array1.any? { |e| CONST.include?(e) }
        RUBY
      end

      it 'does not register an offense when using `array1.any? { |e| include?(e) }`' do
        expect_no_offenses(<<~RUBY)
          array1.any? { |e| include?(e) }
        RUBY
      end

      it 'does not register an offense when using `array1.any? { |e| member?(e) }`' do
        expect_no_offenses(<<~RUBY)
          array1.any? { |e| member?(e) }
        RUBY
      end

      it 'does not register an offense when using `any? { |e| array2.member?(e) }`' do
        expect_no_offenses(<<~RUBY)
          any? { |e| array2.member?(e) }
        RUBY
      end

      it 'does not register an offense when using `any? { array2.member?(_1) }`' do
        expect_no_offenses(<<~RUBY)
          any? { array2.member?(_1) }
        RUBY
      end

      it 'registers an offense when using `array1.any? { array2.member?(_1) }`' do
        expect_offense(<<~RUBY)
          array1.any? { array2.member?(_1) }
          ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use `array1.intersect?(array2)` instead of `array1.any? { array2.member?(_1) }`.
        RUBY

        expect_correction(<<~RUBY)
          array1.intersect?(array2)
        RUBY
      end

      context '>= Ruby 3.4', :ruby34 do
        it 'registers an offense when using `array1.any? { array2.member?(it) }`' do
          expect_offense(<<~RUBY)
            array1.any? { array2.member?(it) }
            ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use `array1.intersect?(array2)` instead of `array1.any? { array2.member?(it) }`.
          RUBY

          expect_correction(<<~RUBY)
            array1.intersect?(array2)
          RUBY
        end

        it 'does not register an offense when using `any? { array2.member?(it) }`' do
          expect_no_offenses(<<~RUBY)
            any? { array2.member?(it) }
          RUBY
        end

        it 'registers an offense when using `array1.any? { [1, 2].include?(it) }`' do
          expect_offense(<<~RUBY)
            array1.any? { [1, 2].include?(it) }
            ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use `array1.intersect?([1, 2])` instead of `array1.any? { [1, 2].include?(it) }`.
          RUBY

          expect_correction(<<~RUBY)
            array1.intersect?([1, 2])
          RUBY
        end
      end

      context '<= Ruby 3.3', :ruby33 do
        it 'does not register an offense when using `array1.any? { array2.member?(it) }`' do
          expect_no_offenses(<<~RUBY)
            array1.any? { array2.member?(it) }
          RUBY
        end
      end
    end

    context 'with Array#none?' do
      it 'registers an offense when using `array1.none? { |e| [1, 2].include?(e) }`' do
        expect_offense(<<~RUBY)
          array1.none? { |e| [1, 2].include?(e) }
          ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use `!array1.intersect?([1, 2])` instead of `array1.none? { |e| [1, 2].include?(e) }`.
        RUBY

        expect_correction(<<~RUBY)
          !array1.intersect?([1, 2])
        RUBY
      end

      it 'does not register an offense when the receiver of `include?` may not be an array' do
        expect_no_offenses(<<~RUBY)
          substrings.none? { |substring| string.include?(substring) }
        RUBY
      end

      it 'registers an offense when using `array1.none? { |e| array2.member?(e) }`' do
        expect_offense(<<~RUBY)
          array1.none? { |e| array2.member?(e) }
          ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use `!array1.intersect?(array2)` instead of `array1.none? { |e| array2.member?(e) }`.
        RUBY

        expect_correction(<<~RUBY)
          !array1.intersect?(array2)
        RUBY
      end

      it 'does not register an offense when using `array1&.none? { |e| array2.member?(e) }` ' \
         '(the rewrite would flip the `nil` result)' do
        expect_no_offenses(<<~RUBY)
          array1&.none? { |e| array2.member?(e) }
        RUBY
      end

      it 'does not register an offense when using `array1&.none? { |e| array2.include?(e) }` ' \
         '(the rewrite would flip the `nil` result)' do
        expect_no_offenses(<<~RUBY)
          array1&.none? { |e| array2.include?(e) }
        RUBY
      end

      it 'does not register an offense when using `array1&.none? { array2.include?(_1) }` ' \
         '(the rewrite would flip the `nil` result)' do
        expect_no_offenses(<<~RUBY)
          array1&.none? { array2.include?(_1) }
        RUBY
      end

      it 'registers an offense when using `array1.none? { array2.member?(_1) }`' do
        expect_offense(<<~RUBY)
          array1.none? { array2.member?(_1) }
          ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use `!array1.intersect?(array2)` instead of `array1.none? { array2.member?(_1) }`.
        RUBY

        expect_correction(<<~RUBY)
          !array1.intersect?(array2)
        RUBY
      end

      it 'does not register an offense when using `array1.none? { member?(_1) }`' do
        expect_no_offenses(<<~RUBY)
          array1.none? { member?(_1) }
        RUBY
      end

      context '>= Ruby 3.4', :ruby34 do
        it 'registers an offense when using `array1.none? { array2.member?(it) }`' do
          expect_offense(<<~RUBY)
            array1.none? { array2.member?(it) }
            ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use `!array1.intersect?(array2)` instead of `array1.none? { array2.member?(it) }`.
          RUBY

          expect_correction(<<~RUBY)
            !array1.intersect?(array2)
          RUBY
        end
      end

      context '<= Ruby 3.3', :ruby33 do
        it 'does not register an offense when using `array1.none? { array2.member?(it) }`' do
          expect_no_offenses(<<~RUBY)
            array1.none? { array2.member?(it) }
          RUBY
        end
      end
    end

    context 'when `AllCops/ActiveSupportExtensionsEnabled: true`' do
      let(:config) do
        RuboCop::Config.new('AllCops' => {
                              'TargetRubyVersion' => '3.1',
                              'ActiveSupportExtensionsEnabled' => true
                            })
      end

      it 'registers an offense when using `([1, 2, 3] & [4, 5, 6]).present?`' do
        expect_offense(<<~RUBY)
          ([1, 2, 3] & [4, 5, 6]).present?
          ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use `[1, 2, 3].intersect?([4, 5, 6])` instead of `([1, 2, 3] & [4, 5, 6]).present?`.
        RUBY

        expect_correction(<<~RUBY)
          [1, 2, 3].intersect?([4, 5, 6])
        RUBY
      end

      it 'registers an offense when using `(conditions.pluck("type") & %w[customer_country ip_country]).blank?`' do
        expect_offense(<<~RUBY)
          (conditions.pluck("type") & %w[customer_country ip_country]).blank?
          ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use `!conditions.pluck("type").intersect?(%w[customer_country ip_country])` instead of `(conditions.pluck("type") & %w[customer_country ip_country]).blank?`.
        RUBY

        expect_correction(<<~RUBY)
          !conditions.pluck("type").intersect?(%w[customer_country ip_country])
        RUBY
      end

      it 'registers an offense for `a.intersection(b).present?`' do
        expect_offense(<<~RUBY)
          a.intersection(b).present?
          ^^^^^^^^^^^^^^^^^^^^^^^^^^ Use `a.intersect?(b)` instead of `a.intersection(b).present?`.
        RUBY

        expect_correction(<<~RUBY)
          a.intersect?(b)
        RUBY
      end

      it 'registers an offense for `a.intersection(b).blank?`' do
        expect_offense(<<~RUBY)
          a.intersection(b).blank?
          ^^^^^^^^^^^^^^^^^^^^^^^^ Use `!a.intersect?(b)` instead of `a.intersection(b).blank?`.
        RUBY

        expect_correction(<<~RUBY)
          !a.intersect?(b)
        RUBY
      end

      it 'does not register an offense when using `alpha & beta`' do
        expect_no_offenses(<<~RUBY)
          alpha & beta
        RUBY
      end
    end
  end
end
