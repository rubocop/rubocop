# frozen_string_literal: true

RSpec.describe RuboCop::Cop::Layout::EmptyLineBetweenDefs, :config do
  let(:cop_config) { { 'AllowAdjacentOneLineDefs' => false } }

  it 'finds offenses in inner classes' do
    expect_offense(<<~RUBY)
      class K
        def m
        end

        class J
          def n
          end
          def o
          ^^^^^ Expected 1 empty line between method definitions; found 0.
          end
        end

        # checks something
        def p
        end
      end
    RUBY

    expect_correction(<<~RUBY)
      class K
        def m
        end

        class J
          def n
          end

          def o
          end
        end

        # checks something
        def p
        end
      end
    RUBY
  end

  context 'when there are only comments between defs' do
    it 'registers an offense' do
      expect_offense(<<~RUBY)
        class J
          def n
          end # n-related
          # checks something o-related
          # and more
          def o
          ^^^^^ Expected 1 empty line between method definitions; found 0.
          end
        end
      RUBY

      expect_correction(<<~RUBY)
        class J
          def n
          end # n-related

          # checks something o-related
          # and more
          def o
          end
        end
      RUBY
    end
  end

  context 'conditional method definitions' do
    it 'accepts defs inside a conditional without blank lines in between' do
      expect_no_offenses(<<~RUBY)
        if condition
          def foo
            true
          end
        else
          def foo
            false
          end
        end
      RUBY
    end

    it 'registers an offense for consecutive defs inside a conditional' do
      expect_offense(<<~RUBY)
        if condition
          def foo
            true
          end
          def bar
          ^^^^^^^ Expected 1 empty line between method definitions; found 0.
            true
          end
        else
          def foo
            false
          end
        end
      RUBY

      expect_correction(<<~RUBY)
        if condition
          def foo
            true
          end

          def bar
            true
          end
        else
          def foo
            false
          end
        end
      RUBY
    end
  end

  context 'class methods' do
    context 'adjacent class methods' do
      it 'registers an offense for missing blank line between methods' do
        expect_offense(<<~RUBY)
          class Test
            def self.foo
              true
            end
            def self.bar
            ^^^^^^^^^^^^ Expected 1 empty line between method definitions; found 0.
              true
            end
          end
        RUBY

        expect_correction(<<~RUBY)
          class Test
            def self.foo
              true
            end

            def self.bar
              true
            end
          end
        RUBY
      end
    end

    context 'mixed instance and class methods' do
      it 'registers an offense for missing blank line between methods' do
        expect_offense(<<~RUBY)
          class Test
            def foo
              true
            end
            def self.bar
            ^^^^^^^^^^^^ Expected 1 empty line between method definitions; found 0.
              true
            end
          end
        RUBY

        expect_correction(<<~RUBY)
          class Test
            def foo
              true
            end

            def self.bar
              true
            end
          end
        RUBY
      end
    end
  end

  # Only one def, so rule about empty line *between* defs does not
  # apply.
  it 'accepts a def that follows a line with code' do
    expect_no_offenses(<<~RUBY)
      x = 0
      def m
      end
    RUBY
  end

  # Only one def, so rule about empty line *between* defs does not
  # apply.
  it 'accepts a def that follows code and a comment' do
    expect_no_offenses(<<~RUBY)
      x = 0
      # 123
      def m
      end
    RUBY
  end

  it 'accepts the first def without leading empty line in a class' do
    expect_no_offenses(<<~RUBY)
      class K
        def m
        end
      end
    RUBY
  end

  it 'accepts a def that follows an empty line and then a comment' do
    expect_no_offenses(<<~RUBY)
      class A
        # calculates value
        def m
        end

        private
        # calculates size
        def n
        end
      end
    RUBY
  end

  it 'accepts a def that is the first of a module' do
    expect_no_offenses(<<~RUBY)
      module Util
        public
        #
        def html_escape(s)
        end
      end
    RUBY
  end

  it 'accepts a nested def' do
    expect_no_offenses(<<~RUBY)
      def mock_model(*attributes)
        Class.new do
          def initialize(attrs)
          end
        end
      end
    RUBY
  end

  it 'registers an offense for adjacent one-liners by default' do
    expect_offense(<<~RUBY)
      def a; end
      def b; end
      ^^^^^ Expected 1 empty line between method definitions; found 0.
    RUBY

    expect_correction(<<~RUBY)
      def a; end

      def b; end
    RUBY
  end

  it 'registers an offense when two method definitions are on the same line separated by a semicolon' do
    expect_offense(<<~RUBY)
      def a
      end;def b
          ^^^^^ Expected 1 empty line between method definitions; found 0.
      end
    RUBY

    expect_correction(<<~RUBY)
      def a
      end;

      def b
      end
    RUBY
  end

  it 'autocorrects when there are too many new lines' do
    expect_offense(<<~RUBY)
      def a; end



      def b; end
      ^^^^^ Expected 1 empty line between method definitions; found 3.
    RUBY

    expect_correction(<<~RUBY)
      def a; end

      def b; end
    RUBY
  end

  it 'treats lines with whitespaces as blank' do
    expect_no_offenses(<<~RUBY)
      class J
        def n
        end

        def o
        end
      end
    RUBY
  end

  it "doesn't allow more than the required number of newlines" do
    expect_offense(<<~RUBY)
      class A
        def n
        end


        def o
        ^^^^^ Expected 1 empty line between method definitions; found 2.
        end
      end
    RUBY

    expect_correction(<<~RUBY)
      class A
        def n
        end

        def o
        end
      end
    RUBY
  end

  it 'registers an offense for multiple one-liners on the same line' do
    expect_offense(<<~RUBY)
      def a; end; def b; end
                  ^^^^^ Expected 1 empty line between method definitions; found 0.
    RUBY

    expect_correction(<<~RUBY)
      def a; end;#{trailing_whitespace}

      def b; end
    RUBY
  end

  context 'when AllowAdjacentOneLineDefs is enabled' do
    let(:cop_config) { { 'AllowAdjacentOneLineDefs' => true } }

    it 'accepts adjacent one-liners' do
      expect_no_offenses(<<~RUBY)
        def a; end
        def b; end
      RUBY
    end

    it 'registers an offense for adjacent defs if some are multi-line' do
      expect_offense(<<~RUBY)
        def a; end
        def b; end
        def c # Not a one-liner, so this is an offense.
        ^^^^^ Expected 1 empty line between method definitions; found 0.
        end
        def d; end # Also an offense since previous was multi-line:
        ^^^^^ Expected 1 empty line between method definitions; found 0.
      RUBY

      expect_correction(<<~RUBY)
        def a; end
        def b; end

        def c # Not a one-liner, so this is an offense.
        end

        def d; end # Also an offense since previous was multi-line:
      RUBY
    end
  end

  context 'when a maximum of empty lines is specified' do
    let(:cop_config) { { 'NumberOfEmptyLines' => [0, 1] } }

    it 'finds no offense for no empty line' do
      expect_no_offenses(<<~RUBY)
        def n
        end
        def o
        end
      RUBY
    end

    it 'finds no offense for one empty line' do
      expect_no_offenses(<<~RUBY)
        def n
        end

        def o
         end
      RUBY
    end

    it 'finds an offense for two empty lines' do
      expect_offense(<<~RUBY)
        def n
        end


        def o
        ^^^^^ Expected 0..1 empty lines between method definitions; found 2.
        end
      RUBY

      expect_correction(<<~RUBY)
        def n
        end

        def o
        end
      RUBY
    end
  end

  context 'when multiple lines between defs are allowed' do
    let(:cop_config) { { 'NumberOfEmptyLines' => 2 } }

    it 'treats lines with whitespaces as blank' do
      expect_offense(<<~RUBY)
        def n
        end

        def o
        ^^^^^ Expected 2 empty lines between method definitions; found 1.
        end
      RUBY

      expect_correction(<<~RUBY)
        def n
        end


        def o
        end
      RUBY
    end

    it 'registers an offense and corrects when there are too many new lines' do
      expect_offense(<<~RUBY)
        def n
        end




        def o
        ^^^^^ Expected 2 empty lines between method definitions; found 4.
        end
      RUBY

      expect_correction(<<~RUBY)
        def n
        end


        def o
        end
      RUBY
    end
  end

  context 'EmptyLineBetweenClassDefs' do
    it 'registers an offense when no empty lines between class and method definitions' do
      expect_offense(<<~RUBY)
        class Foo
        end
        class Baz
        ^^^^^^^^^ Expected 1 empty line between class definitions; found 0.
        end
        def example
        ^^^^^^^^^^^ Expected 1 empty line between method definitions; found 0.
        end
      RUBY

      expect_correction(<<~RUBY)
        class Foo
        end

        class Baz
        end

        def example
        end
      RUBY
    end

    context 'when disabled' do
      let(:cop_config) { { 'EmptyLineBetweenClassDefs' => false } }

      it 'does not register offense' do
        expect_no_offenses(<<~RUBY)
          class Foo
          end
          class Baz
          end
          def example
          end
        RUBY
      end
    end

    context 'with AllowAdjacentOneLineDefs enabled' do
      let(:cop_config) { { 'AllowAdjacentOneLineDefs' => true } }

      it 'does not register offense' do
        expect_no_offenses(<<~RUBY)
          class Foo; end
          class Baz; end
        RUBY
      end
    end
  end

  context 'EmptyLineBetweenModuleDefs' do
    it 'registers an offense when no empty lines between module and method definitions' do
      expect_offense(<<~RUBY)
        module Foo
        end
        module Baz
        ^^^^^^^^^^ Expected 1 empty line between module definitions; found 0.
        end
        def example
        ^^^^^^^^^^^ Expected 1 empty line between method definitions; found 0.
        end
      RUBY

      expect_correction(<<~RUBY)
        module Foo
        end

        module Baz
        end

        def example
        end
      RUBY
    end

    context 'when disabled' do
      let(:cop_config) { { 'EmptyLineBetweenModuleDefs' => false } }

      it 'does not register offense' do
        expect_no_offenses(<<~RUBY)
          module Foo
          end
          module Baz
          end
          def example
          end
        RUBY
      end
    end
  end

  context 'when empty lines between classes and modules together' do
    it 'registers an offense when no empty lines between module and method definitions' do
      expect_offense(<<~RUBY)
        class Foo
        end
        module Baz
        ^^^^^^^^^^ Expected 1 empty line between module definitions; found 0.
        end
        def example
        ^^^^^^^^^^^ Expected 1 empty line between method definitions; found 0.
        end
      RUBY

      expect_correction(<<~RUBY)
        class Foo
        end

        module Baz
        end

        def example
        end
      RUBY
    end
  end

  it 'does not insert the empty line inside a heredoc opened before a method definition' do
    expect_offense(<<~RUBY)
      foo(<<~A); def a; end
        text
      A
      def b
      ^^^^^ Expected 1 empty line between method definitions; found 0.
      end
    RUBY

    expect_correction(<<~RUBY)
      foo(<<~A); def a; end
        text
      A

      def b
      end
    RUBY
  end

  context 'endless methods', :ruby30 do
    context 'between endless and regular methods' do
      it 'registers an offense and corrects' do
        expect_offense(<<~RUBY)
          def foo() = x
          def bar
          ^^^^^^^ Expected 1 empty line between method definitions; found 0.
            y
          end
        RUBY

        expect_correction(<<~RUBY)
          def foo() = x

          def bar
            y
          end
        RUBY
      end
    end

    context 'when the endless method body is a heredoc' do
      it 'registers an offense and corrects after the heredoc, preserving its body' do
        expect_offense(<<~RUBY)
          def foo = <<~TEXT
            hello
          TEXT
          def bar
          ^^^^^^^ Expected 1 empty line between method definitions; found 0.
            y
          end
        RUBY

        expect_correction(<<~RUBY)
          def foo = <<~TEXT
            hello
          TEXT

          def bar
            y
          end
        RUBY
      end
    end

    it 'separates the methods after heredocs opened by a preceding call' do
      expect_offense(<<~RUBY)
        emit(<<~TITLE, <<~BODY); def first = 1
          Title
        TITLE

          Body
        BODY
        def second
        ^^^^^^^^^^ Expected 1 empty line between method definitions; found 0.
          work
        end
      RUBY

      expect_correction(<<~RUBY)
        emit(<<~TITLE, <<~BODY); def first = 1
          Title
        TITLE

          Body
        BODY

        def second
          work
        end
      RUBY
    end

    it 'does not split definitions on a heredoc opening line' do
      expect_offense(<<~RUBY)
        emit(<<~TEXT); def first = 1; def second = 2
                                      ^^^^^^^^^^ Expected 1 empty line between method definitions; found 0.
          text
        TEXT
      RUBY

      expect_no_corrections
    end

    it 'can split the line before a definition that opens a heredoc' do
      expect_offense(<<~RUBY)
        def first = 1; def second = <<~TEXT
                       ^^^^^^^^^^ Expected 1 empty line between method definitions; found 0.
          text
        TEXT
      RUBY

      expect_correction(<<~RUBY)
        def first = 1;#{trailing_whitespace}

        def second = <<~TEXT
          text
        TEXT
      RUBY
    end

    context 'between regular and endless methods' do
      it 'registers an offense and corrects' do
        expect_offense(<<~RUBY)
          def foo
            x
          end
          def bar() = y
          ^^^^^^^ Expected 1 empty line between method definitions; found 0.
        RUBY

        expect_correction(<<~RUBY)
          def foo
            x
          end

          def bar() = y
        RUBY
      end
    end

    context 'between endless class method and regular methods' do
      it 'registers an offense and corrects' do
        expect_offense(<<~RUBY)
          def self.foo = x
          def bar
          ^^^^^^^ Expected 1 empty line between method definitions; found 0.
            y
          end
        RUBY

        expect_correction(<<~RUBY)
          def self.foo = x

          def bar
            y
          end
        RUBY
      end
    end

    context 'between endless class method and regular class methods' do
      it 'registers an offense and corrects' do
        expect_offense(<<~RUBY)
          def self.foo = x
          def self.bar
          ^^^^^^^^^^^^ Expected 1 empty line between method definitions; found 0.
            y
          end
        RUBY

        expect_correction(<<~RUBY)
          def self.foo = x

          def self.bar
            y
          end
        RUBY
      end
    end

    context 'with AllowAdjacentOneLineDefs: false' do
      it 'registers an offense and corrects' do
        expect_offense(<<~RUBY)
          def foo() = x
          def bar() = y
          ^^^^^^^ Expected 1 empty line between method definitions; found 0.
        RUBY

        expect_correction(<<~RUBY)
          def foo() = x

          def bar() = y
        RUBY
      end
    end

    context 'with AllowAdjacentOneLineDefs: true' do
      let(:cop_config) { { 'AllowAdjacentOneLineDefs' => true } }

      it 'does not register an offense' do
        expect_no_offenses(<<~RUBY)
          def foo() = x
          def bar() = y
        RUBY
      end
    end
  end

  context 'DefLikeMacros: [\'foo\']' do
    let(:allow_adjacent_one_line_defs) { true }
    let(:cop_config) do
      {
        'DefLikeMacros' => ['foo'],
        'AllowAdjacentOneLineDefs' => allow_adjacent_one_line_defs
      }
    end

    it 'registers an offense' do
      expect_offense(<<~RUBY)
        foo 'first foo' do
          #foo body
        end
        foo 'second foo' do
        ^^^^^^^^^^^^^^^^^^^ Expected 1 empty line between block definitions; found 0.
          #foo body
        end
      RUBY

      expect_correction(<<~RUBY)
        foo 'first foo' do
          #foo body
        end

        foo 'second foo' do
          #foo body
        end
      RUBY
    end

    it 'registers an offense if next to method' do
      expect_offense(<<~RUBY)
        def foo_first_foo
          #foo body
        end
        foo 'second foo' do
        ^^^^^^^^^^^^^^^^^^^ Expected 1 empty line between block definitions; found 0.
          #foo body
        end
      RUBY

      expect_correction(<<~RUBY)
        def foo_first_foo
          #foo body
        end

        foo 'second foo' do
          #foo body
        end
      RUBY
    end

    it 'registers an offense if next to numblock' do
      expect_offense(<<~RUBY)
        foo 'first foo' do
          #foo body
        end
        foo 'second foo' do
        ^^^^^^^^^^^^^^^^^^^ Expected 1 empty line between block definitions; found 0.
          _1
        end
      RUBY

      expect_correction(<<~RUBY)
        foo 'first foo' do
          #foo body
        end

        foo 'second foo' do
          _1
        end
      RUBY
    end

    it 'registers an offense if next to itblock', :ruby34 do
      expect_offense(<<~RUBY)
        foo 'first foo' do
          #foo body
        end
        foo 'second foo' do
        ^^^^^^^^^^^^^^^^^^^ Expected 1 empty line between block definitions; found 0.
          it
        end
      RUBY

      expect_correction(<<~RUBY)
        foo 'first foo' do
          #foo body
        end

        foo 'second foo' do
          it
        end
      RUBY
    end

    it 'does not register offense' do
      expect_no_offenses(<<~RUBY)
        foo 'first foo' do
          #foo body
        end

        foo 'second foo' do
          #foo body
        end
      RUBY
    end

    it 'does not register offense for non registered macro names' do
      expect_no_offenses(<<~RUBY)
        bar "bar" do
          #bar body
        end
        foo 'first foo' do
          #foo body
        end

        sig {void}
        foo 'second foo' do
          #foo body
        end
      RUBY
    end

    it 'does not register an offense for single-line macros' do
      expect_no_offenses(<<~RUBY)
        foo :first_attribute
        foo :second_attribute
      RUBY
    end

    context 'and AllowAdjacentOneLineDefs: false' do
      let(:allow_adjacent_one_line_defs) { false }

      it 'registers an offense for macros that take no block' do
        expect_offense(<<~RUBY)
          foo :first_attribute
          foo :second_attribute
          ^^^^^^^^^^^^^^^^^^^^^ Expected 1 empty line between send definitions; found 0.
        RUBY

        expect_correction(<<~RUBY)
          foo :first_attribute

          foo :second_attribute
        RUBY
      end
    end
  end

  context 'when a method call is sandwiched between definitions' do
    it 'registers offenses and corrects' do
      expect_offense(<<~RUBY)
        def foo
        end
        call_something("here")
        ^^^^^^^^^^^^^^^^^^^^^^ Expected 1 empty line between the definition and the method call; found 0.
        def bar
        ^^^^^^^ Expected 1 empty line between the definition and the method call; found 0.
        end
      RUBY

      expect_correction(<<~RUBY)
        def foo
        end

        call_something("here")

        def bar
        end
      RUBY
    end

    it 'does not register an offense when the call is attached to the following definition' do
      expect_no_offenses(<<~RUBY)
        def foo
        end

        sig { void }
        def bar
        end
      RUBY
    end

    it 'does not register an offense when the call is attached to the preceding definition' do
      expect_no_offenses(<<~RUBY)
        def foo
        end
        memoize :foo

        def bar
        end
      RUBY
    end

    it 'does not register an offense when there are empty lines around the method call' do
      expect_no_offenses(<<~RUBY)
        def foo
        end

        call_something("here")

        def bar
        end
      RUBY
    end

    it 'does not register an offense when the method call is not between two definitions' do
      expect_no_offenses(<<~RUBY)
        def foo
        end
        call_something("here")
      RUBY
    end

    it 'does not register an offense for alias between definitions' do
      expect_no_offenses(<<~RUBY)
        def foo
        end
        alias bar foo
        def baz
        end
      RUBY
    end

    it 'does not register an offense for alias_method between definitions' do
      expect_no_offenses(<<~RUBY)
        def foo
        end
        alias_method(:bar, :foo)
        def baz
        end
      RUBY
    end

    it 'does not register an offense for a visibility modifier between definitions' do
      expect_no_offenses(<<~RUBY)
        def foo
        end
        private
        def bar
        end
      RUBY
    end

    %i[module_function private_class_method public_class_method
       private_constant public_constant].each do |modifier|
      it "does not register an offense for `#{modifier}` between definitions" do
        expect_no_offenses(<<~RUBY)
          def self.foo
          end
          #{modifier} :foo
          def bar
          end
        RUBY
      end
    end

    it 'does not register an offense when `NumberOfEmptyLines` permits no empty lines' do
      cop_config['NumberOfEmptyLines'] = [0, 1]

      expect_no_offenses(<<~RUBY)
        def foo
        end
        call_something("here")
        def bar
        end
      RUBY
    end

    it 'registers offenses when a call with a heredoc argument is sandwiched between definitions' do
      expect_offense(<<~RUBY)
        def foo
        end
        call_something(<<~TEXT)
        ^^^^^^^^^^^^^^^^^^^^^^^ Expected 1 empty line between the definition and the method call; found 0.
          text
        TEXT
        def bar
        ^^^^^^^ Expected 1 empty line between the definition and the method call; found 0.
        end
      RUBY

      expect_correction(<<~RUBY)
        def foo
        end

        call_something(<<~TEXT)
          text
        TEXT

        def bar
        end
      RUBY
    end

    it 'registers offenses when the method call is sandwiched between a class and a method definition' do
      expect_offense(<<~RUBY)
        class Foo
        end
        call_something("here")
        ^^^^^^^^^^^^^^^^^^^^^^ Expected 1 empty line between the definition and the method call; found 0.
        def bar
        ^^^^^^^ Expected 1 empty line between the definition and the method call; found 0.
        end
      RUBY

      expect_correction(<<~RUBY)
        class Foo
        end

        call_something("here")

        def bar
        end
      RUBY
    end

    it 'registers offenses when a safe navigation call is sandwiched between definitions' do
      expect_offense(<<~RUBY)
        def foo
        end
        bar&.baz
        ^^^^^^^^ Expected 1 empty line between the definition and the method call; found 0.
        def qux
        ^^^^^^^ Expected 1 empty line between the definition and the method call; found 0.
        end
      RUBY

      expect_correction(<<~RUBY)
        def foo
        end

        bar&.baz

        def qux
        end
      RUBY
    end

    it 'registers offenses when a method call with a block is sandwiched between definitions' do
      expect_offense(<<~RUBY)
        def foo
        end
        arr.map { |x| x + 1 }
        ^^^^^^^^^^^^^^^^^^^^^ Expected 1 empty line between the definition and the method call; found 0.
        def bar
        ^^^^^^^ Expected 1 empty line between the definition and the method call; found 0.
        end
      RUBY

      expect_correction(<<~RUBY)
        def foo
        end

        arr.map { |x| x + 1 }

        def bar
        end
      RUBY
    end

    it 'registers offenses when a method call with a do block is sandwiched between definitions' do
      expect_offense(<<~RUBY)
        def foo
        end
        arr.map do |x|
        ^^^^^^^^^^^^^^ Expected 1 empty line between the definition and the method call; found 0.
          x + 1
        end
        def bar
        ^^^^^^^ Expected 1 empty line between the definition and the method call; found 0.
        end
      RUBY

      expect_correction(<<~RUBY)
        def foo
        end

        arr.map do |x|
          x + 1
        end

        def bar
        end
      RUBY
    end

    it 'does not register an offense for a statement that is not a method call' do
      expect_no_offenses(<<~RUBY)
        def foo
        end
        x = 1
        def bar
        end
      RUBY
    end

    context 'with AllowAdjacentOneLineDefs: true' do
      let(:cop_config) { { 'AllowAdjacentOneLineDefs' => true } }

      it 'does not register an offense for single line definitions' do
        expect_no_offenses(<<~RUBY)
          def foo; end
          call_something("here")
          def bar; end
        RUBY
      end
    end
  end
end
