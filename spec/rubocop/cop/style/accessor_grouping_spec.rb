# frozen_string_literal: true

RSpec.describe RuboCop::Cop::Style::AccessorGrouping, :config do
  context 'when EnforcedStyle is grouped' do
    let(:cop_config) { { 'EnforcedStyle' => 'grouped' } }

    it 'registers an offense and corrects when using separated accessors' do
      expect_offense(<<~RUBY)
        class Foo
          attr_reader :bar1
          ^^^^^^^^^^^^^^^^^ Group together all `attr_reader` attributes.
          attr_reader :bar2
          ^^^^^^^^^^^^^^^^^ Group together all `attr_reader` attributes.
          attr_accessor :quux
          attr_reader :bar3, :bar4
          ^^^^^^^^^^^^^^^^^^^^^^^^ Group together all `attr_reader` attributes.
          other_macro :zoo
        end
      RUBY

      expect_correction(<<~RUBY)
        class Foo
          attr_reader :bar1, :bar2, :bar3, :bar4
          attr_accessor :quux
          other_macro :zoo
        end
      RUBY
    end

    it 'registers an offense and corrects when using separated accessors with different access modifiers' do
      expect_offense(<<~RUBY)
        class Foo
          attr_reader :bar1
          ^^^^^^^^^^^^^^^^^ Group together all `attr_reader` attributes.
          attr_reader :bar2
          ^^^^^^^^^^^^^^^^^ Group together all `attr_reader` attributes.

          protected
          attr_accessor :quux

          private
          attr_reader :baz1, :baz2
          ^^^^^^^^^^^^^^^^^^^^^^^^ Group together all `attr_reader` attributes.
          attr_writer :baz3
          attr_reader :baz4
          ^^^^^^^^^^^^^^^^^ Group together all `attr_reader` attributes.

          public
          attr_reader :bar3
          ^^^^^^^^^^^^^^^^^ Group together all `attr_reader` attributes.
          other_macro :zoo
        end
      RUBY

      expect_correction(<<~RUBY)
        class Foo
          attr_reader :bar1, :bar2, :bar3

          protected
          attr_accessor :quux

          private
          attr_reader :baz1, :baz2, :baz4
          attr_writer :baz3

          public
          other_macro :zoo
        end
      RUBY
    end

    it 'registers an offense and corrects when using separated accessors within eigenclass' do
      expect_offense(<<~RUBY)
        class Foo
          attr_reader :bar

          class << self
            attr_reader :baz1, :baz2
            ^^^^^^^^^^^^^^^^^^^^^^^^ Group together all `attr_reader` attributes.
            attr_reader :baz3
            ^^^^^^^^^^^^^^^^^ Group together all `attr_reader` attributes.

            private

            attr_reader :quux1
            ^^^^^^^^^^^^^^^^^^ Group together all `attr_reader` attributes.
            attr_reader :quux2
            ^^^^^^^^^^^^^^^^^^ Group together all `attr_reader` attributes.
          end
        end
      RUBY

      expect_correction(<<~RUBY)
        class Foo
          attr_reader :bar

          class << self
            attr_reader :baz1, :baz2, :baz3

            private

            attr_reader :quux1, :quux2
          end
        end
      RUBY
    end

    it 'does not register an offense when using grouped accessors' do
      expect_no_offenses(<<~RUBY)
        class Foo
          attr_reader :bar, :baz
        end
      RUBY
    end

    it 'does not register offense for accessors with comments' do
      expect_no_offenses(<<~RUBY)
        class Foo
          # @return [String] value of foo
          attr_reader :one, :two

          attr_reader :four
        end
      RUBY
    end

    it 'does not register an offense for accessors with other methods' do
      expect_no_offenses(<<~RUBY)
        class Foo
          extend T::Sig

          annotation_method :one
          attr_reader :one

          annotation_method :two
          attr_reader :two

          sig { returns(Integer) }
          attr_reader :three
        end
      RUBY
    end

    it 'does not register an offense for grouped accessors below a typechecked accessor method' do
      expect_no_offenses(<<~RUBY)
        class Foo
          extend T::Sig

          sig { returns(Integer) }
          attr_reader :one

          attr_reader :two, :three
        end
      RUBY
    end

    it 'registers an offense for grouped accessors distinct from a typechecked accessor method' do
      expect_offense(<<~RUBY)
        class Foo
          extend T::Sig

          sig { returns(Integer) }
          attr_reader :one

          attr_reader :two, :three
          ^^^^^^^^^^^^^^^^^^^^^^^^ Group together all `attr_reader` attributes.

          attr_reader :four
          ^^^^^^^^^^^^^^^^^ Group together all `attr_reader` attributes.
        end
      RUBY

      expect_correction(<<~RUBY)
        class Foo
          extend T::Sig

          sig { returns(Integer) }
          attr_reader :one

          attr_reader :two, :three, :four
        end
      RUBY
    end

    it 'registers an offense for accessors with method definitions' do
      expect_offense(<<~RUBY)
        class Foo
          def foo
          end
          attr_reader :one
          ^^^^^^^^^^^^^^^^ Group together all `attr_reader` attributes.

          def bar
          end
          attr_reader :two
          ^^^^^^^^^^^^^^^^ Group together all `attr_reader` attributes.
        end
      RUBY

      expect_correction(<<~RUBY)
        class Foo
          def foo
          end
          attr_reader :one, :two

          def bar
          end
        end
      RUBY
    end

    it 'registers an offense and corrects if at least two separate accessors without comments' do
      expect_offense(<<~RUBY)
        class Foo
          # @return [String] value of foo
          attr_reader :one, :two

          # [String] Some bar value return
          attr_reader :three

          attr_reader :four
          ^^^^^^^^^^^^^^^^^ Group together all `attr_reader` attributes.
          attr_reader :five
          ^^^^^^^^^^^^^^^^^ Group together all `attr_reader` attributes.
        end
      RUBY

      expect_correction(<<~RUBY)
        class Foo
          # @return [String] value of foo
          attr_reader :one, :two

          # [String] Some bar value return
          attr_reader :three

          attr_reader :four, :five
        end
      RUBY
    end

    it 'registers an offense and correct if the same accessor is listed twice' do
      expect_offense(<<~RUBY)
        class Foo
          attr_reader :one
          ^^^^^^^^^^^^^^^^ Group together all `attr_reader` attributes.
          attr_reader :two
          ^^^^^^^^^^^^^^^^ Group together all `attr_reader` attributes.
          attr_reader :one
          ^^^^^^^^^^^^^^^^ Group together all `attr_reader` attributes.
        end
      RUBY

      expect_correction(<<~RUBY)
        class Foo
          attr_reader :one, :two
        end
      RUBY
    end

    it 'does not register an offense when the same accessor is given more than once in the same statement' do
      expect_no_offenses(<<~RUBY)
        class Foo
          attr_reader :one, :one
        end
      RUBY
    end

    it 'does not register an offense for grouped accessors having RBS::Inline annotation' do
      expect_no_offenses(<<~RUBY)
        class Foo
          attr_reader :one #: String

          attr_reader :two, :three
        end
      RUBY
    end

    it 'registers an offense for grouped accessors having non-RBS::Inline annotation' do
      expect_offense(<<~RUBY)
        class Foo
          attr_reader :one # comment #: String
          ^^^^^^^^^^^^^^^^ Group together all `attr_reader` attributes.
          attr_reader :two, :three
          ^^^^^^^^^^^^^^^^^^^^^^^^ Group together all `attr_reader` attributes.
        end
      RUBY

      expect_correction(<<~RUBY)
        class Foo
          attr_reader :one, :two, :three # comment #: String
        end
      RUBY
    end

    it 'does not register an offense when the result of an accessor is assigned' do
      expect_no_offenses(<<~RUBY)
        class Foo
          names = attr_reader :bar
        end
      RUBY
    end

    it 'does not register an offense for an accessor in a numbered parameter block', :ruby27 do
      expect_no_offenses(<<~RUBY)
        class Foo
          NAMES.each { attr_reader _1 }
        end
      RUBY
    end

    it 'does not register an offense for an accessor in an `it` block', :ruby34 do
      expect_no_offenses(<<~RUBY)
        class Foo
          NAMES.each { attr_reader it }
        end
      RUBY
    end

    context 'when constant is used in accessor' do
      it 'registers and corrects an offense considering ordering of constant' do
        expect_offense(<<~RUBY)
          class Foo
            attr_reader :one
            ^^^^^^^^^^^^^^^^ Group together all `attr_reader` attributes.
            OTHER_ATTRS = %i[two three].freeze

            attr_reader(*OTHER_ATTRS)
            ^^^^^^^^^^^^^^^^^^^^^^^^^ Group together all `attr_reader` attributes.
          end
        RUBY

        expect_correction(<<~RUBY)
          class Foo
            OTHER_ATTRS = %i[two three].freeze

            attr_reader :one, *OTHER_ATTRS
          end
        RUBY
      end

      it 'registers and corrects when there is no attr_reader after constant' do
        expect_offense(<<~RUBY)
          class Foo
            attr_reader :one
            ^^^^^^^^^^^^^^^^ Group together all `attr_reader` attributes.
            attr_reader :bar
            ^^^^^^^^^^^^^^^^ Group together all `attr_reader` attributes.

            OTHER_ATTRS = %i[two three].freeze
          end
        RUBY

        expect_correction(<<~RUBY)
          class Foo
            attr_reader :one, :bar

            OTHER_ATTRS = %i[two three].freeze
          end
        RUBY
      end
    end
  end

  context 'when EnforcedStyle is separated' do
    let(:cop_config) { { 'EnforcedStyle' => 'separated' } }

    it 'registers an offense and corrects when using grouped accessors' do
      expect_offense(<<~RUBY)
        class Foo
          attr_reader :bar, :baz
          ^^^^^^^^^^^^^^^^^^^^^^ Use one attribute per `attr_reader`.
          attr_accessor :quux
          other_macro :zoo, :woo
        end
      RUBY

      expect_correction(<<~RUBY)
        class Foo
          attr_reader :bar
          attr_reader :baz
          attr_accessor :quux
          other_macro :zoo, :woo
        end
      RUBY
    end

    it 'registers an offense and corrects when using grouped accessors with different access modifiers' do
      expect_offense(<<~RUBY)
        class Foo
          attr_reader :bar1, :bar2
          ^^^^^^^^^^^^^^^^^^^^^^^^ Use one attribute per `attr_reader`.

          protected
          attr_accessor :quux

          private
          attr_reader :baz1, :baz2
          ^^^^^^^^^^^^^^^^^^^^^^^^ Use one attribute per `attr_reader`.
          attr_writer :baz3
          attr_reader :baz4

          public
          attr_reader :bar3
          other_macro :zoo
        end
      RUBY

      expect_correction(<<~RUBY)
        class Foo
          attr_reader :bar1
          attr_reader :bar2

          protected
          attr_accessor :quux

          private
          attr_reader :baz1
          attr_reader :baz2
          attr_writer :baz3
          attr_reader :baz4

          public
          attr_reader :bar3
          other_macro :zoo
        end
      RUBY
    end

    it 'registers an offense and corrects when using grouped accessors within eigenclass' do
      expect_offense(<<~RUBY)
        class Foo
          attr_reader :bar

          class << self
            attr_reader :baz1, :baz2
            ^^^^^^^^^^^^^^^^^^^^^^^^ Use one attribute per `attr_reader`.
            attr_reader :baz3

            private

            attr_reader :quux1, :quux2
            ^^^^^^^^^^^^^^^^^^^^^^^^^^ Use one attribute per `attr_reader`.
          end
        end
      RUBY

      expect_correction(<<~RUBY)
        class Foo
          attr_reader :bar

          class << self
            attr_reader :baz1
            attr_reader :baz2
            attr_reader :baz3

            private

            attr_reader :quux1
            attr_reader :quux2
          end
        end
      RUBY
    end

    it 'does not register an offense when using separated accessors' do
      expect_no_offenses(<<~RUBY)
        class Foo
          attr_reader :bar
          attr_reader :baz
        end
      RUBY
    end

    it 'does not register an offense for grouped accessors with comments' do
      expect_no_offenses(<<~RUBY)
        class Foo
          # Some comment
          attr_reader :one, :two
        end
      RUBY
    end

    it 'does not register an offense if the same accessor is listed twice' do
      expect_no_offenses(<<~RUBY)
        class Foo
          attr_reader :one
          attr_reader :two
          attr_reader :one
        end
      RUBY
    end

    it 'registers an offense and corrects when the same accessor is given more than once in the same statement' do
      expect_offense(<<~RUBY)
        class Foo
          attr_reader :one, :two, :one
          ^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use one attribute per `attr_reader`.
        end
      RUBY

      expect_correction(<<~RUBY)
        class Foo
          attr_reader :one
          attr_reader :two
        attr_reader :one
        end
      RUBY
    end

    it 'registers an offense and corrects when other method is followed by a space and grouped accessors' do
      expect_offense(<<~RUBY)
        class Foo
          other_macro :zoo, :woo

          attr_reader :foo, :bar
          ^^^^^^^^^^^^^^^^^^^^^^ Use one attribute per `attr_reader`.
        end
      RUBY

      expect_correction(<<~RUBY)
        class Foo
          other_macro :zoo, :woo

          attr_reader :foo
          attr_reader :bar
        end
      RUBY
    end

    it 'does not register an offense when the result of a grouped accessor is assigned' do
      expect_no_offenses(<<~RUBY)
        class Foo
          names = attr_reader :bar, :baz
        end
      RUBY
    end

    it 'does not register an offense when the result of a grouped accessor is conditionally assigned' do
      expect_no_offenses(<<~RUBY)
        class Foo
          names ||= attr_reader :bar, :baz
        end
      RUBY
    end

    it 'does not register an offense for a grouped accessor with a modifier conditional' do
      expect_no_offenses(<<~RUBY)
        class Foo
          attr_reader :bar, :baz unless condition
        end
      RUBY
    end

    it 'does not register an offense for a grouped accessor with a modifier `rescue`' do
      expect_no_offenses(<<~RUBY)
        class Foo
          attr_reader :bar, :baz rescue nil
        end
      RUBY
    end

    it 'registers an offense and corrects when a block is the only expression in the class' do
      expect_offense(<<~RUBY)
        class Foo
          included do
            attr_reader :bar, :baz
            ^^^^^^^^^^^^^^^^^^^^^^ Use one attribute per `attr_reader`.
          end
        end
      RUBY

      expect_correction(<<~RUBY)
        class Foo
          included do
            attr_reader :bar
            attr_reader :baz
          end
        end
      RUBY
    end

    it 'registers an offense and corrects a grouped accessor in a numbered parameter block', :ruby27 do
      expect_offense(<<~RUBY)
        class Foo
          NAMES.each do
            attr_reader _1, :bar
            ^^^^^^^^^^^^^^^^^^^^ Use one attribute per `attr_reader`.
          end
        end
      RUBY

      expect_correction(<<~RUBY)
        class Foo
          NAMES.each do
            attr_reader _1
            attr_reader :bar
          end
        end
      RUBY
    end

    it 'registers an offense and corrects a grouped accessor in an `it` block', :ruby34 do
      expect_offense(<<~RUBY)
        class Foo
          NAMES.each do
            attr_reader it, :bar
            ^^^^^^^^^^^^^^^^^^^^ Use one attribute per `attr_reader`.
          end
        end
      RUBY

      expect_correction(<<~RUBY)
        class Foo
          NAMES.each do
            attr_reader it
            attr_reader :bar
          end
        end
      RUBY
    end

    context 'when there are comments for attributes with parentheses' do
      it 'registers and corrects an offense' do
        expect_offense(<<~RUBY)
          class Foo
            attr_reader(
            ^^^^^^^^^^^^ Use one attribute per `attr_reader`.
              # comment one
              :one,
              # comment two A
              :two, # comment two B
              :three # comment three
            )
          end
        RUBY

        expect_correction(<<~RUBY)
          class Foo
            # comment one
          attr_reader :one
            # comment two A
            # comment two B
            attr_reader :two
            # comment three
            attr_reader :three
          end
        RUBY
      end
    end

    context 'when there are comments for attributes without parentheses' do
      it 'registers and corrects an offense' do
        expect_offense(<<~RUBY)
          class Foo
            attr_reader :a, # comment a
            ^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use one attribute per `attr_reader`.
              :b, # comment b
              :c # comment c
          end
        RUBY

        expect_correction(<<~RUBY)
          class Foo
            # comment a
          attr_reader :a
            # comment b
            attr_reader :b
            # comment c
            attr_reader :c
          end
        RUBY
      end
    end

    context 'when there is a trailing comment on a single-line declaration' do
      it 'registers an offense and does not duplicate the comment' do
        expect_offense(<<~RUBY)
          class Foo
            attr_reader :bar, :baz # trailing comment
            ^^^^^^^^^^^^^^^^^^^^^^ Use one attribute per `attr_reader`.
          end
        RUBY

        expect_correction(<<~RUBY)
          class Foo
            # trailing comment
          attr_reader :bar
            attr_reader :baz
          end
        RUBY
      end
    end
  end
end
