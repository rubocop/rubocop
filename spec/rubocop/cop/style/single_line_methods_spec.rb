# frozen_string_literal: true

RSpec.describe RuboCop::Cop::Style::SingleLineMethods, :config do
  let(:config) do
    RuboCop::Config.new('AllCops' => all_cops_config,
                        'Style/SingleLineMethods' => cop_config,
                        'Layout/IndentationWidth' => { 'Width' => 2 },
                        'Style/EndlessMethod' => { 'Enabled' => false })
  end
  let(:cop_config) { { 'AllowIfMethodIsEmpty' => true } }

  it 'registers an offense for a single-line method' do
    expect_offense(<<~RUBY)
      def some_method; body end
      ^^^^^^^^^^^^^^^^^^^^^^^^^ Avoid single-line method definitions.
      def link_to(name, url); {:name => name}; end
      ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Avoid single-line method definitions.
      def @table.columns; super; end
      ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Avoid single-line method definitions.
    RUBY

    expect_correction(<<~RUBY)
      def some_method;#{trailing_whitespace}
        body#{trailing_whitespace}
      end
      def link_to(name, url);#{trailing_whitespace}
        {:name => name};#{trailing_whitespace}
      end
      def @table.columns;#{trailing_whitespace}
        super;#{trailing_whitespace}
      end
    RUBY
  end

  it 'registers an offense for a single-line method and method body is enclosed in parentheses' do
    expect_offense(<<~RUBY)
      def foo() (do_something) end
      ^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Avoid single-line method definitions.
    RUBY

    expect_correction(<<~RUBY)
      def foo()#{trailing_whitespace}
        (do_something)#{trailing_whitespace}
      end
    RUBY
  end

  it 'does not split a singleton method with a heredoc body' do
    expect_offense(<<~RUBY)
      def self.render; <<~TEXT; end
      ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Avoid single-line method definitions.
        Welcome
      TEXT
    RUBY

    expect_no_corrections
  end

  it 'splits a method before a heredoc opener on the same line' do
    expect_offense(<<~RUBY)
      def render; body; end; with(<<~TEXT)
      ^^^^^^^^^^^^^^^^^^^^^ Avoid single-line method definitions.
        Welcome
      TEXT
    RUBY

    expect_correction(<<~RUBY)
      def render;#{trailing_whitespace}
        body;#{trailing_whitespace}
      end; with(<<~TEXT)
        Welcome
      TEXT
    RUBY
  end

  context 'when AllowIfMethodIsEmpty is disabled' do
    let(:cop_config) { { 'AllowIfMethodIsEmpty' => false } }

    it 'does not split an empty method after a heredoc opener' do
      expect_offense(<<~RUBY)
        with(<<~TEXT) { def render; end }
                        ^^^^^^^^^^^^^^^ Avoid single-line method definitions.
          Welcome
        TEXT
      RUBY

      expect_no_corrections
    end

    it 'registers an offense for an empty method' do
      expect_offense(<<~RUBY)
        def no_op; end
        ^^^^^^^^^^^^^^ Avoid single-line method definitions.
        def self.resource_class=(klass); end
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Avoid single-line method definitions.
        def @table.columns; end
        ^^^^^^^^^^^^^^^^^^^^^^^ Avoid single-line method definitions.
      RUBY

      expect_correction(<<~RUBY)
        def no_op;#{trailing_whitespace}
        end
        def self.resource_class=(klass);#{trailing_whitespace}
        end
        def @table.columns;#{trailing_whitespace}
        end
      RUBY
    end
  end

  context 'when AllowIfMethodIsEmpty is enabled' do
    let(:cop_config) { { 'AllowIfMethodIsEmpty' => true } }

    it 'accepts a single-line empty method' do
      expect_no_offenses(<<~RUBY)
        def no_op; end
        def self.resource_class=(klass); end
        def @table.columns; end
      RUBY
    end
  end

  it 'accepts a multi-line method' do
    expect_no_offenses(<<~RUBY)
      def some_method
        body
      end
    RUBY
  end

  it 'does not crash on a method with a capitalized name' do
    expect_no_offenses(<<~RUBY)
      def NoSnakeCase
      end
    RUBY
  end

  it 'autocorrects def with semicolon after method name' do
    expect_offense(<<-RUBY.strip_margin('|'))
      |  def some_method; body end # Cmnt
      |  ^^^^^^^^^^^^^^^^^^^^^^^^^ Avoid single-line method definitions.
    RUBY

    expect_correction(<<-RUBY.strip_margin('|'))
      |  # Cmnt
      |  def some_method;#{trailing_whitespace}
      |    body#{trailing_whitespace}
      |  end#{trailing_whitespace}
    RUBY
  end

  it 'autocorrects defs with parentheses after method name' do
    expect_offense(<<-RUBY.strip_margin('|'))
      |  def self.some_method() body end
      |  ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Avoid single-line method definitions.
    RUBY

    expect_correction(<<-RUBY.strip_margin('|'))
      |  def self.some_method()#{trailing_whitespace}
      |    body#{trailing_whitespace}
      |  end
    RUBY
  end

  it 'autocorrects def with argument in parentheses' do
    expect_offense(<<-RUBY.strip_margin('|'))
      |  def some_method(arg) body end
      |  ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Avoid single-line method definitions.
    RUBY

    expect_correction(<<-RUBY.strip_margin('|'))
      |  def some_method(arg)#{trailing_whitespace}
      |    body#{trailing_whitespace}
      |  end
    RUBY
  end

  it 'autocorrects def with argument and no parentheses' do
    expect_offense(<<-RUBY.strip_margin('|'))
      |  def some_method arg; body end
      |  ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Avoid single-line method definitions.
    RUBY

    expect_correction(<<-RUBY.strip_margin('|'))
      |  def some_method arg;#{trailing_whitespace}
      |    body#{trailing_whitespace}
      |  end
    RUBY
  end

  it 'autocorrects def with semicolon before end' do
    expect_offense(<<-RUBY.strip_margin('|'))
      |  def some_method; b1; b2; end
      |  ^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Avoid single-line method definitions.
    RUBY

    expect_correction(<<-RUBY.strip_margin('|'))
      |  def some_method;#{trailing_whitespace}
      |    b1;#{trailing_whitespace}
      |    b2;#{trailing_whitespace}
      |  end
    RUBY
  end

  context 'endless methods', :ruby30 do
    it 'does not register an offense' do
      expect_no_offenses(<<~RUBY)
        def some_method() = x
      RUBY
    end
  end

  context 'when `Style/EndlessMethod` is enabled', :ruby30 do
    before { config['Style/EndlessMethod'] = { 'Enabled' => true }.merge(endless_method_config) }

    shared_examples 'convert to endless method' do
      it 'corrects to an endless method definition' do
        expect_correction(<<~RUBY.strip, source: 'def some_method; body end')
          def some_method() = body
        RUBY
      end

      it 'corrects to an endless class method definition' do
        expect_correction(<<~RUBY.strip, source: 'def self.some_method; body end')
          def self.some_method() = body
        RUBY
      end

      it 'corrects to an endless singleton method definition' do
        expect_correction(<<~RUBY.strip, source: 'def foo.some_method; body end')
          def foo.some_method() = body
        RUBY
      end

      it 'corrects to an endless singleton method definition with a parenthesized receiver' do
        expect_correction(<<~RUBY.strip, source: 'def (foo.bar).some_method; body end')
          def (foo.bar).some_method() = body
        RUBY
      end

      it 'retains comments' do
        source = 'def some_method; body end # comment'
        expect_correction(<<~RUBY.strip, source: source)
          def some_method() = body # comment
        RUBY
      end

      it 'handles arguments properly' do
        expect_correction(<<~RUBY.strip, source: 'def some_method(a, b, c) body end')
          def some_method(a, b, c) = body
        RUBY
      end

      it 'adds parentheses to arguments without parentheses' do
        expect_correction(<<~RUBY.strip, source: 'def some_method a, b = nil; body end')
          def some_method(a, b = nil) = body
        RUBY
      end

      it 'corrects to an endless method definition when method body is a literal' do
        expect_correction(<<~RUBY.strip, source: 'def some_method; 42 end')
          def some_method() = 42
        RUBY
      end

      it 'corrects to an endless method definition when single line method call with parentheses' do
        expect_correction(<<~RUBY.strip, source: 'def index() head(:ok) end')
          def index() = head(:ok)
        RUBY
      end

      it 'corrects to an endless method definition when single line method call without parentheses' do
        expect_correction(<<~RUBY.strip, source: 'def index() head :ok end')
          def index() = head(:ok)
        RUBY
      end

      it 'does not add parens if they are already present' do
        expect_correction(<<~RUBY.strip, source: 'def some_method() body end')
          def some_method() = body
        RUBY
      end

      RuboCop::AST::Node::COMPARISON_OPERATORS.each do |op|
        it "corrects to an endless class method definition when using #{op}" do
          expect_correction(<<~RUBY.strip, source: "def #{op}(other) self #{op} other end")
            def #{op}(other) = self #{op} other
          RUBY
        end
      end

      RuboCop::AST::MethodDispatchNode.const_get(:ARITHMETIC_OPERATORS).each do |op|
        it "corrects to an endless class method definition when using #{op}" do
          expect_correction(<<~RUBY.strip, source: "def foo() bar #{op} baz end")
            def foo() = bar #{op} baz
          RUBY
        end
      end

      it 'registers an offense when a single-line method definition contains `if` modifier' do
        expect_correction(<<~RUBY.strip, source: 'def foo() bar if baz end')
          def foo()#{trailing_whitespace}
            bar if baz#{trailing_whitespace}
          end
        RUBY
      end

      it 'registers an offense when a single-line method definition contains `unless` modifier' do
        expect_correction(<<~RUBY.strip, source: 'def foo() bar unless baz end')
          def foo()#{trailing_whitespace}
            bar unless baz#{trailing_whitespace}
          end
        RUBY
      end

      it 'registers an offense when a single-line method definition contains `while` modifier' do
        expect_correction(<<~RUBY.strip, source: 'def foo() bar while baz end')
          def foo()#{trailing_whitespace}
            bar while baz#{trailing_whitespace}
          end
        RUBY
      end

      it 'registers an offense when a single-line method definition contains `until` modifier' do
        expect_correction(<<~RUBY.strip, source: 'def foo() bar until baz end')
          def foo()#{trailing_whitespace}
            bar until baz#{trailing_whitespace}
          end
        RUBY
      end

      it 'corrects to multiline method definition when the body is an `and` operation' do
        expect_correction(<<~RUBY.strip, source: 'def foo; bar and baz; end')
          def foo;#{trailing_whitespace}
            bar and baz;#{trailing_whitespace}
          end
        RUBY
      end

      it 'corrects to multiline method definition when the body is an `or` operation' do
        expect_correction(<<~RUBY.strip, source: 'def foo; bar or baz; end')
          def foo;#{trailing_whitespace}
            bar or baz;#{trailing_whitespace}
          end
        RUBY
      end

      it 'corrects to multiline method definition when the body is a one-line pattern match with `=>`' do
        expect_correction(<<~RUBY.strip, source: 'def foo(x); x => Integer; end')
          def foo(x);#{trailing_whitespace}
            x => Integer;#{trailing_whitespace}
          end
        RUBY
      end

      it 'corrects to multiline method definition when the body is a one-line pattern match with `in`' do
        expect_correction(<<~RUBY.strip, source: 'def foo?(x); x in Integer; end')
          def foo?(x);#{trailing_whitespace}
            x in Integer;#{trailing_whitespace}
          end
        RUBY
      end

      it 'corrects to multiline method definition when the body is a `begin...end while` loop' do
        expect_correction(<<~RUBY.strip, source: 'def foo; begin bar end while baz; end')
          def foo;#{trailing_whitespace}
            begin bar end while baz;#{trailing_whitespace}
          end
        RUBY
      end

      it 'corrects to an endless method definition when the body is a `&&` operation' do
        expect_correction(<<~RUBY.strip, source: 'def foo; bar && baz; end')
          def foo() = bar && baz
        RUBY
      end

      it 'corrects to multiline method definition when the method is followed by `&&`' do
        expect_correction(<<~RUBY.strip, source: 'def foo; bar; end && baz')
          def foo;#{trailing_whitespace}
            bar;#{trailing_whitespace}
          end && baz
        RUBY
      end

      it 'corrects to multiline method definition when the method is followed by `||`' do
        expect_correction(<<~RUBY.strip, source: 'def foo; bar; end || baz')
          def foo;#{trailing_whitespace}
            bar;#{trailing_whitespace}
          end || baz
        RUBY
      end

      it 'corrects to multiline method definition when the method is the receiver of a method call' do
        expect_correction(<<~RUBY.strip, source: 'def foo; bar; end.to_proc')
          def foo;#{trailing_whitespace}
            bar;#{trailing_whitespace}
          end.to_proc
        RUBY
      end

      it 'corrects to multiline method definition when the method is the receiver of an operator' do
        expect_correction(<<~RUBY.strip, source: 'def foo; bar; end == :foo')
          def foo;#{trailing_whitespace}
            bar;#{trailing_whitespace}
          end == :foo
        RUBY
      end

      it 'corrects to multiline method definition when the method is a ternary condition' do
        expect_correction(<<~RUBY.strip, source: 'def foo; bar; end ? a : b')
          def foo;#{trailing_whitespace}
            bar;#{trailing_whitespace}
          end ? a : b
        RUBY
      end

      it 'corrects to multiline method definition when the method is followed by a `rescue` modifier' do
        expect_correction(<<~RUBY.strip, source: 'def foo; bar; end rescue nil')
          def foo;#{trailing_whitespace}
            bar;#{trailing_whitespace}
          end rescue nil
        RUBY
      end

      it 'corrects to multiline method definition when the method starts a range' do
        expect_correction(<<~RUBY.strip, source: 'def foo; bar; end..baz')
          def foo;#{trailing_whitespace}
            bar;#{trailing_whitespace}
          end..baz
        RUBY
      end

      it 'corrects to multiline method definition when the method ends the left operand of `||`' do
        expect_correction(<<~RUBY.strip, source: 'a && def foo; bar; end || baz')
          a && def foo;#{trailing_whitespace}
                 bar;#{trailing_whitespace}
               end || baz
        RUBY
      end

      it 'corrects to an endless method definition when the method is followed by `and`' do
        expect_correction(<<~RUBY.strip, source: 'def foo; bar; end and baz')
          def foo() = bar and baz
        RUBY
      end

      it 'corrects to an endless method definition when the method is followed by an `if` modifier' do
        expect_correction(<<~RUBY.strip, source: 'def foo; bar; end if baz')
          def foo() = bar if baz
        RUBY
      end

      it 'corrects to an endless method definition when the method is the body of a `begin` with `rescue`' do
        expect_correction(<<~RUBY, source: <<~SOURCE)
          begin
            def foo() = bar
          rescue
          end
        RUBY
          begin
            def foo; bar; end
          rescue
          end
        SOURCE
      end

      it 'corrects to multiline method definition when the body is a multiple assignment' do
        expect_correction(<<~RUBY.strip, source: 'def foo; a, b = bar; end')
          def foo;#{trailing_whitespace}
            a, b = bar;#{trailing_whitespace}
          end
        RUBY
      end

      it 'corrects to multiline method definition when the body assigns multiple values' do
        expect_correction(<<~RUBY.strip, source: 'def foo; @foo = 1, 2; end')
          def foo;#{trailing_whitespace}
            @foo = 1, 2;#{trailing_whitespace}
          end
        RUBY
      end

      it 'corrects to multiline method definition when the body assigns a splat' do
        expect_correction(<<~RUBY.strip, source: 'def foo; @foo = *bar; end')
          def foo;#{trailing_whitespace}
            @foo = *bar;#{trailing_whitespace}
          end
        RUBY
      end

      it 'corrects to an endless method definition when the body assigns an array literal' do
        expect_correction(<<~RUBY.strip, source: 'def foo; @foo = [1, 2]; end')
          def foo() = @foo = [1, 2]
        RUBY
      end

      it 'corrects to multiline method definition when the body assigns a command call' do
        expect_correction(<<~RUBY.strip, source: 'def foo; @foo = bar baz; end')
          def foo;#{trailing_whitespace}
            @foo = bar baz;#{trailing_whitespace}
          end
        RUBY
      end

      it 'corrects to multiline method definition when the body negates a command call' do
        expect_correction(<<~RUBY.strip, source: 'def foo; !obj.do_something bar; end')
          def foo;#{trailing_whitespace}
            !obj.do_something bar;#{trailing_whitespace}
          end
        RUBY
      end

      it 'corrects to multiline method definition when the body is an endless method with a command call body', :ruby34 do
        expect_correction(<<~RUBY.strip, source: 'def foo; def bar = baz qux; end')
          def foo;#{trailing_whitespace}
            def bar = baz qux;#{trailing_whitespace}
          end
        RUBY
      end

      it 'does not to an endless class method definition when using `return`' do
        expect_correction(<<~RUBY.strip, source: 'def foo(argument) return bar(argument); end')
          def foo(argument)#{trailing_whitespace}
            return bar(argument);#{trailing_whitespace}
          end
        RUBY
      end

      it 'corrects to multiline method definition when the body is an `alias`' do
        expect_correction(<<~RUBY.strip, source: 'def foo; alias bar baz; end')
          def foo;#{trailing_whitespace}
            alias bar baz;#{trailing_whitespace}
          end
        RUBY
      end

      it 'does not to an endless class method definition when using `break`', :ruby32, unsupported_on: :prism do
        expect_correction(<<~RUBY.strip, source: 'def foo(argument) break bar(argument); end')
          def foo(argument)#{trailing_whitespace}
            break bar(argument);#{trailing_whitespace}
          end
        RUBY
      end

      it 'does not to an endless class method definition when using `next`', :ruby32, unsupported_on: :prism do
        expect_correction(<<~RUBY.strip, source: 'def foo(argument) next bar(argument); end')
          def foo(argument)#{trailing_whitespace}
            next bar(argument);#{trailing_whitespace}
          end
        RUBY
      end

      # NOTE: Setter method cannot be defined in the endless method definition.
      it 'corrects to multiline method definition when defining setter method' do
        expect_correction(<<~RUBY.chop, source: 'def foo=(foo) @foo = foo end')
          def foo=(foo)#{trailing_whitespace}
            @foo = foo#{trailing_whitespace}
          end
        RUBY
      end

      it 'corrects to a normal method if the method body contains multiple statements' do
        expect_correction(<<~RUBY.strip, source: 'def some_method; foo; bar end')
          def some_method;#{trailing_whitespace}
            foo;#{trailing_whitespace}
            bar#{trailing_whitespace}
          end
        RUBY
      end

      context 'with AllowIfMethodIsEmpty: false' do
        let(:cop_config) { { 'AllowIfMethodIsEmpty' => false } }

        it 'does not turn a method with no body into an endless method' do
          expect_correction(<<~RUBY.strip, source: 'def some_method; end')
            def some_method;#{trailing_whitespace}
            end
          RUBY
        end

        it 'corrects only the outer method when an empty method is defined in its body' do
          expect_correction(<<~RUBY.strip, source: 'def x; def y; end; end', loop: false)
            def x() = def y; end
          RUBY
        end

        it 'corrects only the outer method when an empty method is nested deeper in its body' do
          expect_correction(<<~RUBY.strip, source: 'def x; [def y; end]; end', loop: false)
            def x() = [def y; end]
          RUBY
        end
      end

      context 'with AllowIfMethodIsEmpty: true' do
        let(:cop_config) { { 'AllowIfMethodIsEmpty' => true } }

        it 'does not correct' do
          expect_no_offenses('def some_method; end')
        end
      end
    end

    context 'with `disallow` style' do
      let(:endless_method_config) { { 'EnforcedStyle' => 'disallow' } }

      it 'corrects to a normal method' do
        expect_correction(<<~RUBY.strip, source: 'def some_method; body end')
          def some_method;#{trailing_whitespace}
            body#{trailing_whitespace}
          end
        RUBY
      end
    end

    context 'with `allow_single_line` style' do
      let(:endless_method_config) { { 'EnforcedStyle' => 'allow_single_line' } }

      it_behaves_like 'convert to endless method'

      it 'corrects a method definition passed as an argument with a command body', :ruby34 do
        expect_correction(<<~RUBY.strip, source: 'private def a(x); bar :baz, x; end')
          private def a(x) = bar(:baz, x)
        RUBY
      end

      it 'corrects a method definition passed as an argument with a `do...end` block body to a normal method' do
        expect_correction(<<~RUBY.strip, source: 'private def a; bar do baz end; end')
          private def a;#{trailing_whitespace}
                    bar do baz end;#{trailing_whitespace}
                  end
        RUBY
      end
    end

    context 'with `allow_always` style' do
      let(:endless_method_config) { { 'EnforcedStyle' => 'allow_always' } }

      it_behaves_like 'convert to endless method'
    end

    context 'with `require_single_line` style' do
      let(:endless_method_config) { { 'EnforcedStyle' => 'require_single_line' } }

      it_behaves_like 'convert to endless method'
    end

    context 'with `require_always` style' do
      let(:endless_method_config) { { 'EnforcedStyle' => 'require_always' } }

      it_behaves_like 'convert to endless method'
    end

    context 'prior to ruby 3.0', :ruby27, unsupported_on: :prism do
      let(:endless_method_config) { { 'EnforcedStyle' => 'allow_always' } }

      it 'corrects to a multiline method' do
        expect_correction(<<~RUBY.strip, source: 'def some_method; body end')
          def some_method;#{trailing_whitespace}
            body#{trailing_whitespace}
          end
        RUBY
      end
    end
  end

  context 'when `Style/EndlessMethod` is disabled', :ruby30 do
    before { config['Style/EndlessMethod'] = { 'Enabled' => false } }

    it 'corrects to a normal method' do
      expect_correction(<<~RUBY.strip, source: 'def some_method; body end')
        def some_method;#{trailing_whitespace}
          body#{trailing_whitespace}
        end
      RUBY
    end
  end
end
