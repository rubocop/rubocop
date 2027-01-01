# frozen_string_literal: true

RSpec.describe RuboCop::Cop::Style::AmbiguousEndlessMethodDefinition, :config do
  context 'Ruby >= 3.0', :ruby30 do
    it 'does not register an offense for a non endless method' do
      expect_no_offenses(<<~RUBY)
        def foo
        end
      RUBY
    end

    %i[and or if unless while until].each do |operator|
      context "with #{operator}" do
        it "does not register an offense for a non endless method followed by `#{operator}`" do
          expect_no_offenses(<<~RUBY)
            def foo
            end #{operator} bar
          RUBY
        end

        it 'does not register an offense when the operator is already wrapped in parens' do
          expect_no_offenses(<<~RUBY)
            def foo = (true #{operator} bar)
          RUBY
        end

        it 'does not register an offense when the method definition is already wrapped in parens' do
          expect_no_offenses(<<~RUBY)
            (def foo = true) #{operator} bar
          RUBY
        end

        unless %i[and or].include?(operator)
          it "does not register an offense for non-modifier `#{operator}`" do
            expect_no_offenses(<<~RUBY)
              #{operator} bar
                def foo = true
              end
            RUBY
          end
        end

        it "registers an offense and corrects an endless method followed by `#{operator}`" do
          expect_offense(<<~RUBY, operator: operator)
            def foo = true #{operator} bar
            ^^^^^^^^^^^^^^^^{operator}^^^^ Avoid using `#{operator}` statements with endless methods.
          RUBY

          expect_correction(<<~RUBY)
            def foo
              true
            end #{operator} bar
          RUBY
        end

        it "registers an offense and corrects a singleton endless method followed by `#{operator}`" do
          expect_offense(<<~RUBY, operator: operator)
            def self.foo = true #{operator} bar
            ^^^^^^^^^^^^^^^^^^^^^{operator}^^^^ Avoid using `#{operator}` statements with endless methods.
          RUBY

          expect_correction(<<~RUBY)
            def self.foo
              true
            end #{operator} bar
          RUBY
        end
      end
    end

    it 'does not register an offense for `&&`' do
      expect_no_offenses(<<~RUBY)
        def foo = true && bar
      RUBY
    end

    it 'does not register an offense for `||`' do
      expect_no_offenses(<<~RUBY)
        def foo = true || bar
      RUBY
    end

    it 'does not correct a method after a heredoc opener on the same line' do
      expect_offense(<<~RUBY)
        emit(<<~TEXT); def names = rows.map do |row|
                       ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Avoid using `if` statements with endless methods.
          text
        TEXT
          row.name
        end if condition
      RUBY

      expect_no_corrections
    end

    it 'does not separate a default argument heredoc from its body' do
      expect_offense(<<~RUBY)
        def trim(s = <<~TEXT) = s.then do |value|
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Avoid using `if` statements with endless methods.
          text
        TEXT
          value.strip
        end if condition
      RUBY

      expect_no_corrections
    end

    it 'does not register an offense when the body has a heredoc' do
      expect_no_offenses(<<~RUBY)
        def foo = bar(<<~EOS) if baz
          text
        EOS
      RUBY
    end

    it 'registers an offense when only the condition has a heredoc' do
      expect_offense(<<~RUBY)
        def foo = bar if baz(<<~EOS)
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Avoid using `if` statements with endless methods.
          text
        EOS
      RUBY

      expect_correction(<<~RUBY)
        def foo
          bar
        end if baz(<<~EOS)
          text
        EOS
      RUBY
    end
  end
end
