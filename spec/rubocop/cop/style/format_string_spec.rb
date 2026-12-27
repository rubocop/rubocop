# frozen_string_literal: true

RSpec.describe RuboCop::Cop::Style::FormatString, :config do
  context 'when enforced style is sprintf' do
    let(:cop_config) { { 'EnforcedStyle' => 'sprintf' } }

    it 'registers an offense for a string followed by something' do
      expect_offense(<<~RUBY)
        puts "%d" % 10
                  ^ Favor `sprintf` over `String#%`.
      RUBY

      expect_correction(<<~RUBY)
        puts sprintf("%d", 10)
      RUBY
    end

    it 'registers an offense for something followed by an array' do
      expect_offense(<<~RUBY)
        puts x % [10, 11]
               ^ Favor `sprintf` over `String#%`.
      RUBY

      expect_correction(<<~RUBY)
        puts sprintf(x, 10, 11)
      RUBY
    end

    it 'registers an offense for something followed by a percent array' do
      expect_offense(<<~'RUBY')
        puts x % %w[a b]
               ^ Favor `sprintf` over `String#%`.
        puts x % %i[a b]
               ^ Favor `sprintf` over `String#%`.
        puts x % %W[#{a} b]
               ^ Favor `sprintf` over `String#%`.
      RUBY

      expect_correction(<<~'RUBY')
        puts sprintf(x, *%w[a b])
        puts sprintf(x, *%i[a b])
        puts sprintf(x, *%W[#{a} b])
      RUBY
    end

    it 'registers an offense for String#% with a hash argument' do
      expect_offense(<<~RUBY)
        puts x % { a: 10, b: 11 }
               ^ Favor `sprintf` over `String#%`.
      RUBY

      expect_correction(<<~RUBY)
        puts sprintf(x, a: 10, b: 11)
      RUBY
    end

    context 'when using a known autocorrectable method that does not convert to an array' do
      it 'registers an offense for `to_s`' do
        expect_offense(<<~RUBY)
          puts "%s" % a.to_s
                    ^ Favor `sprintf` over `String#%`.
        RUBY

        expect_correction(<<~RUBY)
          puts sprintf("%s", a.to_s)
        RUBY
      end

      it 'registers an offense for `to_h`' do
        expect_offense(<<~RUBY)
          puts "%s" % a.to_h
                    ^ Favor `sprintf` over `String#%`.
        RUBY

        expect_correction(<<~RUBY)
          puts sprintf("%s", a.to_h)
        RUBY
      end

      it 'registers an offense for `to_i`' do
        expect_offense(<<~RUBY)
          puts "%s" % a.to_i
                    ^ Favor `sprintf` over `String#%`.
        RUBY

        expect_correction(<<~RUBY)
          puts sprintf("%s", a.to_i)
        RUBY
      end

      it 'registers an offense for `to_f`' do
        expect_offense(<<~RUBY)
          puts "%s" % a.to_f
                    ^ Favor `sprintf` over `String#%`.
        RUBY

        expect_correction(<<~RUBY)
          puts sprintf("%s", a.to_f)
        RUBY
      end

      it 'registers an offense for `to_r`' do
        expect_offense(<<~RUBY)
          puts "%s" % a.to_r
                    ^ Favor `sprintf` over `String#%`.
        RUBY

        expect_correction(<<~RUBY)
          puts sprintf("%s", a.to_r)
        RUBY
      end

      it 'registers an offense for `to_d`' do
        expect_offense(<<~RUBY)
          puts "%s" % a.to_d
                    ^ Favor `sprintf` over `String#%`.
        RUBY

        expect_correction(<<~RUBY)
          puts sprintf("%s", a.to_d)
        RUBY
      end

      it 'registers an offense for `to_sym`' do
        expect_offense(<<~RUBY)
          puts "%s" % a.to_sym
                    ^ Favor `sprintf` over `String#%`.
        RUBY

        expect_correction(<<~RUBY)
          puts sprintf("%s", a.to_sym)
        RUBY
      end
    end

    it 'registers an offense for variable argument but does not autocorrect' do
      expect_offense(<<~RUBY)
        puts "%f" % a
                  ^ Favor `sprintf` over `String#%`.
      RUBY

      expect_no_corrections
    end

    it 'registers an offense for variable argument and assignment but does not autocorrect' do
      expect_offense(<<~RUBY)
        a = something()
        puts "%d" % a
                  ^ Favor `sprintf` over `String#%`.
      RUBY

      expect_no_corrections
    end

    it 'does not register an offense for numbers' do
      expect_no_offenses('puts 10 % 4')
    end

    it 'does not register an offense for ambiguous cases' do
      expect_no_offenses('puts x % Y')
    end

    it 'works if the first operand contains embedded expressions' do
      expect_offense(<<~'RUBY')
        puts "#{x * 5} %d #{@test}" % 10
                                    ^ Favor `sprintf` over `String#%`.
      RUBY

      expect_correction(<<~'RUBY')
        puts sprintf("#{x * 5} %d #{@test}", 10)
      RUBY
    end

    it 'registers an offense for format' do
      expect_offense(<<~RUBY)
        format(something, a, b)
        ^^^^^^ Favor `sprintf` over `format`.
      RUBY

      expect_correction(<<~RUBY)
        sprintf(something, a, b)
      RUBY
    end

    it 'registers an offense for format with 2 arguments' do
      expect_offense(<<~RUBY)
        format("%X", 123)
        ^^^^^^ Favor `sprintf` over `format`.
      RUBY

      expect_correction(<<~RUBY)
        sprintf("%X", 123)
      RUBY
    end
  end

  context 'when enforced style is format' do
    let(:cop_config) { { 'EnforcedStyle' => 'format' } }

    it 'registers an offense for a string followed by something' do
      expect_offense(<<~RUBY)
        puts "%d" % 10
                  ^ Favor `format` over `String#%`.
      RUBY

      expect_correction(<<~RUBY)
        puts format("%d", 10)
      RUBY
    end

    it 'registers an offense for something followed by an array' do
      expect_offense(<<~RUBY)
        puts x % [10, 11]
               ^ Favor `format` over `String#%`.
      RUBY

      expect_correction(<<~RUBY)
        puts format(x, 10, 11)
      RUBY
    end

    it 'registers an offense for something followed by a percent array' do
      expect_offense(<<~'RUBY')
        puts x % %w[a b]
               ^ Favor `format` over `String#%`.
        puts x % %i[a b]
               ^ Favor `format` over `String#%`.
        puts x % %W[#{a} b]
               ^ Favor `format` over `String#%`.
      RUBY

      expect_correction(<<~'RUBY')
        puts format(x, *%w[a b])
        puts format(x, *%i[a b])
        puts format(x, *%W[#{a} b])
      RUBY
    end

    it 'registers an offense for something followed by a hash' do
      expect_offense(<<~RUBY)
        puts x % { a: 10, b: 11 }
               ^ Favor `format` over `String#%`.
      RUBY

      expect_correction(<<~RUBY)
        puts format(x, a: 10, b: 11)
      RUBY
    end

    context 'when using a known conversion method that does not convert to an array' do
      it 'registers an offense for `to_s`' do
        expect_offense(<<~RUBY)
          puts "%s" % a.to_s
                    ^ Favor `format` over `String#%`.
        RUBY

        expect_correction(<<~RUBY)
          puts format("%s", a.to_s)
        RUBY
      end

      it 'registers an offense for `to_h`' do
        expect_offense(<<~RUBY)
          puts "%s" % a.to_h
                    ^ Favor `format` over `String#%`.
        RUBY

        expect_correction(<<~RUBY)
          puts format("%s", a.to_h)
        RUBY
      end

      it 'registers an offense for `to_i`' do
        expect_offense(<<~RUBY)
          puts "%s" % a.to_i
                    ^ Favor `format` over `String#%`.
        RUBY

        expect_correction(<<~RUBY)
          puts format("%s", a.to_i)
        RUBY
      end

      it 'registers an offense for `to_f`' do
        expect_offense(<<~RUBY)
          puts "%s" % a.to_f
                    ^ Favor `format` over `String#%`.
        RUBY

        expect_correction(<<~RUBY)
          puts format("%s", a.to_f)
        RUBY
      end

      it 'registers an offense for `to_r`' do
        expect_offense(<<~RUBY)
          puts "%s" % a.to_r
                    ^ Favor `format` over `String#%`.
        RUBY

        expect_correction(<<~RUBY)
          puts format("%s", a.to_r)
        RUBY
      end

      it 'registers an offense for `to_d`' do
        expect_offense(<<~RUBY)
          puts "%s" % a.to_d
                    ^ Favor `format` over `String#%`.
        RUBY

        expect_correction(<<~RUBY)
          puts format("%s", a.to_d)
        RUBY
      end

      it 'registers an offense for `to_sym`' do
        expect_offense(<<~RUBY)
          puts "%s" % a.to_sym
                    ^ Favor `format` over `String#%`.
        RUBY

        expect_correction(<<~RUBY)
          puts format("%s", a.to_sym)
        RUBY
      end
    end

    it 'registers an offense for variable argument but does not autocorrect' do
      expect_offense(<<~RUBY)
        puts "%f" % a
                  ^ Favor `format` over `String#%`.
      RUBY

      expect_no_corrections
    end

    %w[@pair @@pair $pair PAIR Foo::PAIR (pair) pair&.foo].each do |argument|
      it "registers an offense for `#{argument}` argument but does not autocorrect" do
        expect_offense(<<~RUBY, argument: argument)
          puts "%s and %s" % %{argument}
                           ^ Favor `format` over `String#%`.
        RUBY

        expect_no_corrections
      end
    end

    it 'registers an offense and corrects a safe navigation known conversion method argument' do
      expect_offense(<<~RUBY)
        puts "%s" % a&.to_s
                  ^ Favor `format` over `String#%`.
      RUBY

      expect_correction(<<~RUBY)
        puts format("%s", a&.to_s)
      RUBY
    end

    it 'does not register an offense for numbers' do
      expect_no_offenses('puts 10 % 4')
    end

    it 'does not register an offense for ambiguous cases' do
      expect_no_offenses('puts x % Y')
    end

    it 'works if the first operand contains embedded expressions' do
      expect_offense(<<~'RUBY')
        puts "#{x * 5} %d #{@test}" % 10
                                    ^ Favor `format` over `String#%`.
      RUBY

      expect_correction(<<~'RUBY')
        puts format("#{x * 5} %d #{@test}", 10)
      RUBY
    end

    it 'registers an offense for sprintf' do
      expect_offense(<<~RUBY)
        sprintf(something, a, b)
        ^^^^^^^ Favor `format` over `sprintf`.
      RUBY

      expect_correction(<<~RUBY)
        format(something, a, b)
      RUBY
    end

    it 'registers an offense for sprintf with 2 arguments' do
      expect_offense(<<~RUBY)
        sprintf('%020d', 123)
        ^^^^^^^ Favor `format` over `sprintf`.
      RUBY

      expect_correction(<<~RUBY)
        format('%020d', 123)
      RUBY
    end

    it 'does not autocorrect String#% with variable argument and assignment' do
      expect_offense(<<~RUBY)
        a = something()
        puts "%d" % a
                  ^ Favor `format` over `String#%`.
      RUBY

      expect_no_corrections
    end
  end

  context 'when enforced style is percent' do
    let(:cop_config) { { 'EnforcedStyle' => 'percent' } }

    it 'registers an offense for format' do
      expect_offense(<<~RUBY)
        format(something, a)
        ^^^^^^ Favor `String#%` over `format`.
      RUBY

      expect_correction(<<~RUBY)
        something % a
      RUBY
    end

    it 'registers an offense for format with 3 arguments' do
      expect_offense(<<~RUBY)
        format(something, a, b)
        ^^^^^^ Favor `String#%` over `format`.
      RUBY

      expect_correction(<<~RUBY)
        something % [a, b]
      RUBY
    end

    it 'registers an offense for format with a hash argument' do
      expect_offense(<<~RUBY)
        format(something, a: 10, b: 11)
        ^^^^^^ Favor `String#%` over `format`.
      RUBY

      expect_correction(<<~RUBY)
        something % { a: 10, b: 11 }
      RUBY
    end

    it 'registers an offense for format with a braced hash argument' do
      expect_offense(<<~RUBY)
        format(something, { a: 10, b: 11 })
        ^^^^^^ Favor `String#%` over `format`.
      RUBY

      expect_correction(<<~RUBY)
        something % { a: 10, b: 11 }
      RUBY
    end

    it 'registers an offense for format with a splatted hash literal argument' do
      expect_offense(<<~RUBY)
        format(something, *{ a: 10, b: 11 })
        ^^^^^^ Favor `String#%` over `format`.
      RUBY

      expect_correction(<<~RUBY)
        something % { a: 10, b: 11 }.to_a
      RUBY
    end

    it 'registers an offense for format nested in the arguments of format' do
      expect_offense(<<~RUBY)
        format(something, a: format(other, b: 1))
                             ^^^^^^ Favor `String#%` over `format`.
        ^^^^^^ Favor `String#%` over `format`.
      RUBY

      expect_correction(<<~RUBY)
        something % { a: other % { b: 1 } }
      RUBY
    end

    it 'parenthesizes a single argument that binds looser than `%`' do
      expect_offense(<<~RUBY)
        format('%s', a ? b : c)
        ^^^^^^ Favor `String#%` over `format`.
      RUBY

      expect_correction(<<~RUBY)
        '%s' % (a ? b : c)
      RUBY
    end

    it 'corrects a single splat argument by passing the array to `%`' do
      expect_offense(<<~RUBY)
        format('%s %s', *args)
        ^^^^^^ Favor `String#%` over `format`.
      RUBY

      expect_correction(<<~RUBY)
        '%s %s' % args
      RUBY
    end

    it 'registers an offense for sprintf' do
      expect_offense(<<~RUBY)
        sprintf(something, a)
        ^^^^^^^ Favor `String#%` over `sprintf`.
      RUBY

      expect_correction(<<~RUBY)
        something % a
      RUBY
    end

    it 'registers an offense and corrects when using sprintf with second argument that uses an operator' do
      expect_offense(<<~RUBY)
        format(something, a + 42)
        ^^^^^^ Favor `String#%` over `format`.
      RUBY

      expect_correction(<<~RUBY)
        something % (a + 42)
      RUBY
    end

    it 'registers an offense for sprintf with 3 arguments' do
      expect_offense(<<~RUBY)
        format("%d %04x", 123, 123)
        ^^^^^^ Favor `String#%` over `format`.
      RUBY

      expect_correction(<<~RUBY)
        "%d %04x" % [123, 123]
      RUBY
    end

    it 'registers an offense for sprintf with a hash argument' do
      expect_offense(<<~RUBY)
        sprintf(something, a: 10, b: 11)
        ^^^^^^^ Favor `String#%` over `sprintf`.
      RUBY

      expect_correction(<<~RUBY)
        something % { a: 10, b: 11 }
      RUBY
    end

    it 'accepts format with 1 argument' do
      expect_no_offenses('format :xml')
    end

    it 'accepts sprintf with 1 argument' do
      expect_no_offenses('sprintf :xml')
    end

    it 'accepts format without arguments' do
      expect_no_offenses('format')
    end

    it 'accepts sprintf without arguments' do
      expect_no_offenses('sprintf')
    end

    it 'accepts String#%' do
      expect_no_offenses('puts "%d" % 10')
    end
  end
end
