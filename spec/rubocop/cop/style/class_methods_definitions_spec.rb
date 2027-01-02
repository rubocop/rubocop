# frozen_string_literal: true

RSpec.describe RuboCop::Cop::Style::ClassMethodsDefinitions, :config do
  context 'when EnforcedStyle is def_self' do
    let(:cop_config) { { 'EnforcedStyle' => 'def_self' } }

    it 'registers an offense and corrects when defining class methods with `class << self`' do
      expect_offense(<<~RUBY)
        class A
          class << self
          ^^^^^^^^^^^^^ Do not define public methods within class << self.
            attr_reader :two

            def three
            end
          end
        end
      RUBY

      expect_correction(<<~RUBY)
        class A
          class << self
            attr_reader :two

          end

          def self.three
          end
        end
      RUBY
    end

    it 'does not corrupt a preceding comment that mentions `def <name>`' do
      expect_offense(<<~RUBY)
        class A
          class << self
          ^^^^^^^^^^^^^ Do not define public methods within class << self.
            # See def two for usage
            def two
              :two
            end
          end
        end
      RUBY

      expect_correction(<<~RUBY)
        class A
          # See def two for usage
          def self.two
            :two
          end
        end
      RUBY
    end

    it 'registers an offense and corrects when defining class methods with `class << self` and ' \
       'there is no blank line between method definition and attribute accessor' do
      expect_offense(<<~RUBY)
        class A
          class << self
          ^^^^^^^^^^^^^ Do not define public methods within class << self.
            def three
            end
            attr_reader :two
          end
        end
      RUBY

      expect_correction(<<~RUBY)
        class A
          class << self
            attr_reader :two
          end

          def self.three
          end
        end
      RUBY
    end

    it 'correctly handles methods with annotation comments' do
      expect_offense(<<~RUBY)
        class A
          class << self
          ^^^^^^^^^^^^^ Do not define public methods within class << self.
            attr_reader :one

            # Multiline
            # comment.
            def two
            end
          end
        end
      RUBY

      expect_correction(<<~RUBY)
        class A
          class << self
            attr_reader :one

          end

          # Multiline
          # comment.
          def self.two
          end
        end
      RUBY
    end

    it 'correctly handles class << self containing multiple methods' do
      expect_offense(<<~RUBY)
        class A
          class << self
          ^^^^^^^^^^^^^ Do not define public methods within class << self.
            def one
              :one
            end

            def two
              :two
            end
          end
        end
      RUBY

      expect_correction(<<~RUBY)
        class A
          def self.one
            :one
          end

          def self.two
            :two
          end
        end
      RUBY
    end

    it 'does not expand multiple methods into a single argument' do
      expect_offense(<<~RUBY)
        register(class << self
                 ^^^^^^^^^^^^^ Do not define public methods within class << self.
          def first; end
          def second; end
        end)
      RUBY

      expect_no_corrections
    end

    it 'does not change the return value of a singleton class with other statements' do
      expect_offense(<<~RUBY)
        def setup
          class << self
          ^^^^^^^^^^^^^ Do not define public methods within class << self.
            def first; end
            marker
          end
        end
      RUBY

      expect_no_corrections
    end

    it 'corrects multiple definitions when the last one is still the return value' do
      expect_offense(<<~RUBY)
        def setup
          class << self
          ^^^^^^^^^^^^^ Do not define public methods within class << self.
            def first; end
            def second; end
          end
        end
      RUBY

      expect_correction(<<~RUBY)
        def setup
          def self.first; end

          def self.second; end
        end
      RUBY
    end

    it 'does not move a chained call into an endless method body', :ruby30 do
      expect_offense(<<~RUBY)
        class << self
        ^^^^^^^^^^^^^ Do not define public methods within class << self.
          def first = 1
        end.then { |name| log(name) }
      RUBY

      expect_no_corrections
    end

    it 'corrects a single method in a singleton class passed as an argument' do
      expect_offense(<<~RUBY)
        register(class << self
                 ^^^^^^^^^^^^^ Do not define public methods within class << self.
          def first; end
        end)
      RUBY

      expect_correction(<<~RUBY)
        register(def self.first; end)
      RUBY
    end

    it 'removes empty class << self when correcting' do
      expect_offense(<<~RUBY)
        class A
          def self.one
          end

          class << self
          ^^^^^^^^^^^^^ Do not define public methods within class << self.
            def two
            end

            def three
            end
          end
        end
      RUBY

      expect_correction(<<~RUBY)
        class A
          def self.one
          end

          def self.two
          end

          def self.three
          end
        end
      RUBY
    end

    it 'correctly handles def self.x within class << self' do
      expect_offense(<<~RUBY)
        class A
          class << self
          ^^^^^^^^^^^^^ Do not define public methods within class << self.
            def self.one
            end

            def two
            end
          end
        end
      RUBY

      expect_correction(<<~RUBY)
        class A
          class << self
            def self.one
            end

          end

          def self.two
          end
        end
      RUBY
    end

    it 'registers and corrects offenses when `class << self` is nested in a method of another one' do
      expect_offense(<<~RUBY)
        class A
          class << self
          ^^^^^^^^^^^^^ Do not define public methods within class << self.
            def one
              foo.instance_exec do
                class << self
                ^^^^^^^^^^^^^ Do not define public methods within class << self.
                  def two
                  end
                end
              end
            end
          end
        end
      RUBY

      expect_correction(<<~RUBY, loop: true)
        class A
          def self.one
            foo.instance_exec do
              def self.two
              end
            end
          end
        end
      RUBY
    end

    it 'registers and corrects an offense when defining class methods with `class << self` with comment only body' do
      expect_offense(<<~RUBY)
        class Foo
          class << self
          ^^^^^^^^^^^^^ Do not define public methods within class << self.
            def do_something
              # TODO
            end
          end
        end
      RUBY

      expect_correction(<<~RUBY)
        class Foo
          def self.do_something
            # TODO
          end
        end
      RUBY
    end

    it 'registers and corrects an offense when defining class methods with `class << self` with inline comment' do
      expect_offense(<<~RUBY)
        class Foo
          class << self
          ^^^^^^^^^^^^^ Do not define public methods within class << self.
            def do_something # TODO
            end
          end
        end
      RUBY

      expect_correction(<<~RUBY)
        class Foo
          def self.do_something # TODO
          end
        end
      RUBY
    end

    it 'registers and corrects an offense when a method definition has a trailing comment after `end`' do
      expect_offense(<<~RUBY)
        class Foo
          class << self
          ^^^^^^^^^^^^^ Do not define public methods within class << self.
            def do_something
            end # TODO
          end
        end
      RUBY

      expect_correction(<<~RUBY)
        class Foo
          def self.do_something
          end # TODO
        end
      RUBY
    end

    it 'registers and corrects an offense when a method definition has a trailing semicolon and comment' do
      expect_offense(<<~RUBY)
        class Foo
          class << self
          ^^^^^^^^^^^^^ Do not define public methods within class << self.
            def do_something
            end; # TODO
          end
        end
      RUBY

      expect_correction(<<~RUBY)
        class Foo
          def self.do_something
          end; # TODO
        end
      RUBY
    end

    it 'does not register an offense when `class << self` contains non public methods' do
      expect_no_offenses(<<~RUBY)
        class A
          class << self
            def one
            end

            private

            def two
            end
          end
        end
      RUBY
    end

    it 'does not register an offense when `private` names several methods of `class << self`' do
      expect_no_offenses(<<~RUBY)
        class A
          class << self
            def one
            end

            def two
            end

            private :one, :two
          end
        end
      RUBY
    end

    it 'does not register an offense when class << self does not contain methods' do
      expect_no_offenses(<<~RUBY)
        class A
          class << self
            attr_reader :one
          end
        end
      RUBY
    end

    it 'does not register an offense when defining class methods with `def self.method`' do
      expect_no_offenses(<<~RUBY)
        class A
          def self.one
          end
        end
      RUBY
    end

    it 'does not register an offense when defining singleton methods using `self << object`' do
      expect_no_offenses(<<~RUBY)
        class A
          class << not_self
            def one
            end
          end
        end
      RUBY
    end

    it 'does not register an offense when class << self contains only class methods' do
      expect_no_offenses(<<~RUBY)
        class A
          class << self
            def self.one
            end
          end
        end
      RUBY
    end

    it 'does not register an offense when a method definition shares its last line with the `class << self` end' do
      expect_no_offenses(<<~RUBY)
        class A
          class << self
            def b; end; end
        end
      RUBY
    end

    it 'does not register an offense when a method definition shares its first line with `class << self`' do
      expect_no_offenses(<<~RUBY)
        class A
          class << self; def b; end
          end
        end
      RUBY
    end

    it 'does not register an offense when a method definition shares its first line with other code' do
      expect_no_offenses(<<~RUBY)
        class A
          class << self
            foo; def b; end
          end
        end
      RUBY
    end

    it 'registers an offense and corrects when a method definition is preceded only by a semicolon' do
      expect_offense(<<~RUBY)
        class A
          class << self
          ^^^^^^^^^^^^^ Do not define public methods within class << self.
            ;def b; end
          end
        end
      RUBY

      expect_correction(<<~RUBY)
        class A
          ;def self.b; end
        end
      RUBY
    end

    context 'when CheckPrivateMethods is true' do
      let(:cop_config) do
        { 'EnforcedStyle' => 'def_self', 'CheckPrivateMethods' => true }
      end

      it 'registers an offense and corrects `class << self` with `private` block' do
        expect_offense(<<~RUBY)
          class A
            class << self
            ^^^^^^^^^^^^^ Do not define methods within class << self.
              def one
              end

              private

              # helper comment
              def two
              end
            end
          end
        RUBY

        expect_correction(<<~RUBY)
          class A
            def self.one
            end

            # helper comment
            private_class_method def self.two
            end
          end
        RUBY
      end

      it 'registers an offense and keeps non-method declarations in `class << self`' do
        expect_offense(<<~RUBY)
          class A
            class << self
            ^^^^^^^^^^^^^ Do not define methods within class << self.
              attr_accessor :class_accessor

              def one
              end

              private

              def two
              end
            end
          end
        RUBY

        expect_correction(<<~RUBY)
          class A
            class << self
              attr_accessor :class_accessor



            end

            def self.one
            end

            private_class_method def self.two
            end
          end
        RUBY
      end

      it 'preserves `private` inside `class << self` when non-method declarations follow it' do
        expect_offense(<<~RUBY)
          class A
            class << self
            ^^^^^^^^^^^^^ Do not define methods within class << self.
              def one
              end

              private

              attr_accessor :secret

              def two
              end
            end
          end
        RUBY

        expect_correction(<<~RUBY)
          class A
            class << self

              private

              attr_accessor :secret

            end

            def self.one
            end

            private_class_method def self.two
            end
          end
        RUBY
      end

      it 'registers an offense and corrects `private :method_name`' do
        expect_offense(<<~RUBY)
          class A
            class << self
            ^^^^^^^^^^^^^ Do not define methods within class << self.
              def one
              end

              def two
              end

              private :two
            end
          end
        RUBY

        expect_correction(<<~RUBY)
          class A
            def self.one
            end

            private_class_method def self.two
            end
          end
        RUBY
      end

      it 'registers an offense and corrects inline `private def`' do
        expect_offense(<<~RUBY)
          class A
            class << self
            ^^^^^^^^^^^^^ Do not define methods within class << self.
              private def two
              end
            end
          end
        RUBY

        expect_correction(<<~RUBY)
          class A
            private_class_method def self.two
            end
          end
        RUBY
      end

      it 'does not register an offense when `class << self` contains `protected` methods' do
        expect_no_offenses(<<~RUBY)
          class A
            class << self
              def one
              end

              protected

              def two
              end
            end
          end
        RUBY
      end

      it 'does not change the return value when a private method is the last expression' do
        expect_offense(<<~RUBY)
          def setup
            class << self
            ^^^^^^^^^^^^^ Do not define methods within class << self.
              private def two
              end
            end
          end
        RUBY

        expect_no_corrections
      end
    end
  end

  context 'when EnforcedStyle is self_class' do
    let(:cop_config) { { 'EnforcedStyle' => 'self_class' } }

    it 'registers an offense when defining class methods with `def self.method`' do
      expect_offense(<<~RUBY)
        class A
          def self.one
          ^^^^^^^^^^^^ Use `class << self` to define a class method.
          end
        end
      RUBY
    end

    it 'does not register an offense when defining class methods with `class << self`' do
      expect_no_offenses(<<~RUBY)
        class A
          class << self
            def one
            end
          end
        end
      RUBY
    end

    it 'does not register an offense when defining singleton methods not on self' do
      expect_no_offenses(<<~RUBY)
        object = Object.new
        def object.method
        end
      RUBY
    end
  end
end
