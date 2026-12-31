# frozen_string_literal: true

RSpec.describe RuboCop::Cop::Style::HashSlice, :config do
  shared_examples 'include?' do
    context 'using `include?`' do
      it 'does not register an offense when using `select` and calling `!include?` method with symbol array' do
        expect_no_offenses(<<~RUBY)
          {foo: 1, bar: 2, baz: 3}.select { |k, v| !%i[foo bar].include?(k) }
        RUBY
      end

      it 'registers and corrects an offense when using `reject` and calling `!include?` method with symbol array' do
        expect_offense(<<~RUBY)
          {foo: 1, bar: 2, baz: 3}.reject { |k, v| !%i[foo bar].include?(k) }
                                   ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use `slice(:foo, :bar)` instead.
        RUBY

        expect_correction(<<~RUBY)
          {foo: 1, bar: 2, baz: 3}.slice(:foo, :bar)
        RUBY
      end

      it 'registers and corrects an offense when using `filter` and calling `include?` method with symbol array' do
        expect_offense(<<~RUBY)
          {foo: 1, bar: 2, baz: 3}.filter { |k, v| [:foo, :bar].include?(k) }
                                   ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use `slice(:foo, :bar)` instead.
        RUBY

        expect_correction(<<~RUBY)
          {foo: 1, bar: 2, baz: 3}.slice(:foo, :bar)
        RUBY
      end

      it 'registers and corrects an offense when using `select` and calling `include?` method with dynamic symbol array' do
        expect_offense(<<~RUBY)
          {foo: 1, bar: 2, baz: 3}.select { |k, v| %I[\#{foo} bar].include?(k) }
                                   ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use `slice(:"\#{foo}", :bar)` instead.
        RUBY

        expect_correction(<<~RUBY)
          {foo: 1, bar: 2, baz: 3}.slice(:"\#{foo}", :bar)
        RUBY
      end

      it 'registers and corrects an offense when using `select` and calling `include?` method with dynamic string array' do
        expect_offense(<<~RUBY)
          {foo: 1, bar: 2, baz: 3}.select { |k, v| %W[\#{foo} bar].include?(k) }
                                   ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use `slice("\#{foo}", 'bar')` instead.
        RUBY

        expect_correction(<<~RUBY)
          {foo: 1, bar: 2, baz: 3}.slice("\#{foo}", 'bar')
        RUBY
      end

      it 'registers and corrects an offense when using `select` and calling `include?` method with symbols that need quotes' do
        expect_offense(<<~RUBY)
          {'content-type': 1, accept: 2, '1': 3}.select { |k, v| %i[content-type accept 1].include?(k) }
                                                 ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use `slice(:"content-type", :accept, :"1")` instead.
        RUBY

        expect_correction(<<~RUBY)
          {'content-type': 1, accept: 2, '1': 3}.slice(:"content-type", :accept, :"1")
        RUBY
      end

      it 'registers and corrects an offense when a `%w` element contains a single quote' do
        expect_offense(<<~'RUBY')
          {'a' => 1}.select { |k, v| %w[a'b cd].include?(k) }
                     ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use `slice('a\'b', 'cd')` instead.
        RUBY

        expect_correction(<<~'RUBY')
          {'a' => 1}.slice('a\'b', 'cd')
        RUBY
      end

      it 'does not register an offense when using `select` and calling `!include?` method with variable' do
        expect_no_offenses(<<~RUBY)
          array = %i[foo bar]
          {foo: 1, bar: 2, baz: 3}.select { |k, v| !array.include?(k) }
        RUBY
      end

      it 'does not register an offense when using `select` and calling `!include?` method with method call' do
        expect_no_offenses(<<~RUBY)
          {foo: 1, bar: 2, baz: 3}.select { |k, v| !array.include?(k) }
        RUBY
      end

      it 'registers an offense when using `select` and `include?`' do
        expect_offense(<<~RUBY)
          {foo: 1, bar: 2, baz: 3}.select { |k, v| [:bar].include?(k) }
                                   ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use `slice(:bar)` instead.
        RUBY

        expect_correction(<<~RUBY)
          {foo: 1, bar: 2, baz: 3}.slice(:bar)
        RUBY
      end

      it 'does not register an offense when using `select` and calling `!include?` method with symbol array and second block value' do
        expect_no_offenses(<<~RUBY)
          {foo: 1, bar: 2, baz: 3}.select { |k, v| ![1, 2].include?(v) }
        RUBY
      end

      it 'does not register an offense when using `select` and calling `include?` method without a receiver' do
        expect_no_offenses(<<~RUBY)
          {foo: 1, bar: 2, baz: 3}.select { |k, v| include?(k) }
        RUBY
      end

      it 'does not register an offense when using `select` and calling `include?` method on empty parentheses' do
        expect_no_offenses(<<~RUBY)
          {foo: 1, bar: 2, baz: 3}.select { |k, v| ().include?(k) }
        RUBY
      end

      it 'does not register an offense when using `select` and calling `include?` method on a key' do
        expect_no_offenses(<<~RUBY)
          {foo: 1, bar: 2, baz: 3}.select { |k, v| k.include?('oo') }
        RUBY
      end

      it 'does not register an offense when using `select` and calling `!include?` method on a key' do
        expect_no_offenses(<<~RUBY)
          {foo: 1, bar: 2, baz: 3}.select { |k, v| !k.include?('oo') }
        RUBY
      end

      it 'does not register an offense when using `select` with `include?` with an inclusive range receiver' do
        expect_no_offenses(<<~RUBY)
          { foo: 1, bar: 2, baz: 3 }.select{ |k, v| (:baa..:bbb).include?(k) }
        RUBY
      end

      it 'does not register an offense when using `select` with `include?` with an exclusive range receiver' do
        expect_no_offenses(<<~RUBY)
          { foo: 1, bar: 2, baz: 3 }.select{ |k, v| (:baa...:bbb).include?(k) }
        RUBY
      end

      it 'does not register an offense when using `select` with `include?` called on the key block variable' do
        expect_no_offenses(<<~RUBY)
          hash.select { |k, v| k.include?('foo') }
        RUBY
      end

      it 'does not register an offense when using `select` with `include?` called on the value block variable' do
        expect_no_offenses(<<~RUBY)
          hash.select { |k, v| v.include?(k) }
        RUBY
      end
    end
  end

  context 'Ruby 2.5 or higher', :ruby25 do
    it 'registers and corrects an offense when using `select` and comparing with `lvar == :sym`' do
      expect_offense(<<~RUBY)
        {foo: 1, bar: 2, baz: 3}.select { |k, v| k == :bar }
                                 ^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use `slice(:bar)` instead.
      RUBY

      expect_correction(<<~RUBY)
        {foo: 1, bar: 2, baz: 3}.slice(:bar)
      RUBY
    end

    it 'registers and corrects an offense when using safe navigation `select` call and comparing with `lvar == :sym`' do
      expect_offense(<<~RUBY)
        {foo: 1, bar: 2, baz: 3}&.select { |k, v| k == :bar }
                                  ^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use `slice(:bar)` instead.
      RUBY

      expect_correction(<<~RUBY)
        {foo: 1, bar: 2, baz: 3}&.slice(:bar)
      RUBY
    end

    it 'registers and corrects an offense when using `select` and comparing with `:sym == lvar`' do
      expect_offense(<<~RUBY)
        {foo: 1, bar: 2, baz: 3}.select { |k, v| :bar == k }
                                 ^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use `slice(:bar)` instead.
      RUBY

      expect_correction(<<~RUBY)
        {foo: 1, bar: 2, baz: 3}.slice(:bar)
      RUBY
    end

    it 'registers and corrects an offense when using `reject` and comparing with `lvar != :sym`' do
      expect_offense(<<~RUBY)
        {foo: 1, bar: 2, baz: 3}.reject { |k, v| k != :bar }
                                 ^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use `slice(:bar)` instead.
      RUBY

      expect_correction(<<~RUBY)
        {foo: 1, bar: 2, baz: 3}.slice(:bar)
      RUBY
    end

    it 'registers and corrects an offense when using `reject` and comparing with `:sym != lvar`' do
      expect_offense(<<~RUBY)
        {foo: 1, bar: 2, baz: 3}.reject { |k, v| :bar != k }
                                 ^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use `slice(:bar)` instead.
      RUBY

      expect_correction(<<~RUBY)
        {foo: 1, bar: 2, baz: 3}.slice(:bar)
      RUBY
    end

    it "registers and corrects an offense when using `select` and comparing with `lvar == 'str'`" do
      expect_offense(<<~RUBY)
        hash.select { |k, v| k == 'str' }
             ^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use `slice('str')` instead.
      RUBY

      expect_correction(<<~RUBY)
        hash.slice('str')
      RUBY
    end

    it 'registers and corrects an offense when using `select` and other than comparison by string and symbol using `eql?`' do
      expect_offense(<<~RUBY)
        hash.select { |k, v| k.eql?(0.0) }
             ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use `slice(0.0)` instead.
      RUBY

      expect_correction(<<~RUBY)
        hash.slice(0.0)
      RUBY
    end

    it 'registers and corrects an offense when using `filter` and comparing with `lvar == :sym`' do
      expect_offense(<<~RUBY)
        {foo: 1, bar: 2, baz: 3}.filter { |k, v| k == :bar }
                                 ^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use `slice(:bar)` instead.
      RUBY

      expect_correction(<<~RUBY)
        {foo: 1, bar: 2, baz: 3}.slice(:bar)
      RUBY
    end

    it_behaves_like 'include?'

    context 'using `in?`' do
      it 'does not register offenses when using `select` and calling `key.in?` method with symbol array' do
        expect_no_offenses(<<~RUBY)
          {foo: 1, bar: 2, baz: 3}.select { |k, v| k.in?(%i[foo bar]) }
        RUBY
      end

      it 'does not register offenses when using safe navigation `select` and calling `key.in?` method with symbol array' do
        expect_no_offenses(<<~RUBY)
          {foo: 1, bar: 2, baz: 3}&.select { |k, v| k.in?(%i[foo bar]) }
        RUBY
      end

      it 'does not register offenses when using `select` and calling `in?` method with key' do
        expect_no_offenses(<<~RUBY)
          {foo: 1, bar: 2, baz: 3}.select { |k, v| %i[foo bar].in?(k) }
        RUBY
      end

      it 'does not register an offense when using `select` with `include?` called on the value block variable' do
        expect_no_offenses(<<~RUBY)
          hash.select { |k, v| k.in?(v) }
        RUBY
      end
    end

    context 'using `exclude?`' do
      it 'does not register offenses when using `select` and calling `!exclude?` method with symbol array' do
        expect_no_offenses(<<~RUBY)
          {foo: 1, bar: 2, baz: 3}.select { |k, v| !%i[foo bar].exclude?(k) }
        RUBY
      end

      it 'does not register offenses when using safe navigation `select` and calling `!exclude?` method with symbol array' do
        expect_no_offenses(<<~RUBY)
          {foo: 1, bar: 2, baz: 3}&.select { |k, v| !%i[foo bar].exclude?(k) }
        RUBY
      end

      it 'does not register an offense when using `select` and calling `exclude?` method on a key' do
        expect_no_offenses(<<~RUBY)
          {foo: 1, bar: 2, baz: 3}.select { |k, v| k.exclude?('oo') }
        RUBY
      end

      it 'does not register an offense when using `select` and calling `!exclude?` method on a key' do
        expect_no_offenses(<<~RUBY)
          {foo: 1, bar: 2, baz: 3}.select { |k, v| !k.exclude?('oo') }
        RUBY
      end

      it 'does not register an offense when using `select` with `!exclude?` called on the value block variable' do
        expect_no_offenses(<<~RUBY)
          hash.select { |k, v| !v.exclude?(k) }
        RUBY
      end
    end

    it 'does not register an offense when using `select` and other than comparison by string and symbol using `==`' do
      expect_no_offenses(<<~RUBY)
        hash.select { |k, v| k == 0.0 }
      RUBY
    end

    it 'does not register an offense when using `reject` and other than comparison by string and symbol using `!=`' do
      expect_no_offenses(<<~RUBY)
        hash.reject { |k, v| k != 0.0 }
      RUBY
    end

    it 'does not register an offense when using `reject` and other than comparison by string and symbol using `==` with bang' do
      expect_no_offenses(<<~RUBY)
        hash.reject { |k, v| !(k == 0.0) }
      RUBY
    end

    it 'does not register an offense when using `select` and other than comparison by string and symbol using `!=` with bang' do
      expect_no_offenses(<<~RUBY)
        hash.select { |k, v| !(k != 0.0) }
      RUBY
    end

    it 'does not register an offense when using `delete_if` and comparing with `lvar == :sym`' do
      expect_no_offenses(<<~RUBY)
        {foo: 1, bar: 2, baz: 3}.delete_if { |k, v| k == :bar }
      RUBY
    end

    it 'does not register an offense when using `keep_if` and comparing with `lvar != :sym`' do
      expect_no_offenses(<<~RUBY)
        {foo: 1, bar: 2, baz: 3}.keep_if { |k, v| k != :bar }
      RUBY
    end

    it 'does not register an offense when comparing with hash value' do
      expect_no_offenses(<<~RUBY)
        {foo: 1, bar: 2, baz: 3}.select { |k, v| v.eql? :bar }
      RUBY
    end

    it 'does not register an offense when using more than two block arguments' do
      expect_no_offenses(<<~RUBY)
        {foo: 1, bar: 2, baz: 3}.select { |k, v, o| k == :bar }
      RUBY
    end

    it 'does not register an offense when calling `include?` method without a param' do
      expect_no_offenses(<<~RUBY)
        {foo: 1, bar: 2, baz: 3}.select { |k, v| %i[foo bar].include? }
      RUBY
    end

    context 'when `AllCops/ActiveSupportExtensionsEnabled: true`' do
      let(:config) do
        RuboCop::Config.new('AllCops' => {
                              'TargetRubyVersion' => '3.0',
                              'ActiveSupportExtensionsEnabled' => true
                            })
      end

      it 'registers and corrects an offense when using `select` and comparing with `lvar == :sym`' do
        expect_offense(<<~RUBY)
          {foo: 1, bar: 2, baz: 3}.select { |k, v| k == :bar }
                                   ^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use `slice(:bar)` instead.
        RUBY

        expect_correction(<<~RUBY)
          {foo: 1, bar: 2, baz: 3}.slice(:bar)
        RUBY
      end

      it 'registers and corrects an offense when using `select` and comparing with `:sym == lvar`' do
        expect_offense(<<~RUBY)
          {foo: 1, bar: 2, baz: 3}.select { |k, v| :bar == k }
                                   ^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use `slice(:bar)` instead.
        RUBY

        expect_correction(<<~RUBY)
          {foo: 1, bar: 2, baz: 3}.slice(:bar)
        RUBY
      end

      it 'registers and corrects an offense when using `reject` and comparing with `lvar != :sym`' do
        expect_offense(<<~RUBY)
          {foo: 1, bar: 2, baz: 3}.reject { |k, v| k != :bar }
                                   ^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use `slice(:bar)` instead.
        RUBY

        expect_correction(<<~RUBY)
          {foo: 1, bar: 2, baz: 3}.slice(:bar)
        RUBY
      end

      it 'registers and corrects an offense when using `reject` and comparing with `:sym != lvar`' do
        expect_offense(<<~RUBY)
          {foo: 1, bar: 2, baz: 3}.reject { |k, v| :bar != k }
                                   ^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use `slice(:bar)` instead.
        RUBY

        expect_correction(<<~RUBY)
          {foo: 1, bar: 2, baz: 3}.slice(:bar)
        RUBY
      end

      it "registers and corrects an offense when using `select` and comparing with `lvar == 'str'`" do
        expect_offense(<<~RUBY)
          hash.select { |k, v| k == 'str' }
               ^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use `slice('str')` instead.
        RUBY

        expect_correction(<<~RUBY)
          hash.slice('str')
        RUBY
      end

      it 'registers and corrects an offense when using `select` and other than comparison by string and symbol using `eql?`' do
        expect_offense(<<~RUBY)
          hash.select { |k, v| k.eql?(0.0) }
               ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use `slice(0.0)` instead.
        RUBY

        expect_correction(<<~RUBY)
          hash.slice(0.0)
        RUBY
      end

      it 'registers and corrects an offense when using `filter` and comparing with `lvar == :sym`' do
        expect_offense(<<~RUBY)
          {foo: 1, bar: 2, baz: 3}.filter { |k, v| k == :bar }
                                   ^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use `slice(:bar)` instead.
        RUBY

        expect_correction(<<~RUBY)
          {foo: 1, bar: 2, baz: 3}.slice(:bar)
        RUBY
      end

      it_behaves_like 'include?'

      context 'using `in?`' do
        it 'registers and corrects an offense when using `select` and calling `key.in?` method with symbol array' do
          expect_offense(<<~RUBY)
            {foo: 1, bar: 2, baz: 3}.select { |k, v| k.in?(%i[foo bar]) }
                                     ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use `slice(:foo, :bar)` instead.
          RUBY

          expect_correction(<<~RUBY)
            {foo: 1, bar: 2, baz: 3}.slice(:foo, :bar)
          RUBY
        end

        it 'registers and corrects an offense when using safe navigation `select` and calling `key.in?` method with symbol array' do
          expect_offense(<<~RUBY)
            {foo: 1, bar: 2, baz: 3}&.select { |k, v| k.in?(%i[foo bar]) }
                                      ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use `slice(:foo, :bar)` instead.
          RUBY

          expect_correction(<<~RUBY)
            {foo: 1, bar: 2, baz: 3}&.slice(:foo, :bar)
          RUBY
        end

        it 'registers and corrects an offense when using `reject` and calling `!key.in?` method with symbol array' do
          expect_offense(<<~RUBY)
            {foo: 1, bar: 2, baz: 3}.reject { |k, v| !k.in?(%i[foo bar]) }
                                     ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use `slice(:foo, :bar)` instead.
          RUBY

          expect_correction(<<~RUBY)
            {foo: 1, bar: 2, baz: 3}.slice(:foo, :bar)
          RUBY
        end

        it 'registers and corrects an offense when using `filter` and calling `key.in?` method with symbol array' do
          expect_offense(<<~RUBY)
            {foo: 1, bar: 2, baz: 3}.filter { |k, v| k.in?(%i[foo bar]) }
                                     ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use `slice(:foo, :bar)` instead.
          RUBY

          expect_correction(<<~RUBY)
            {foo: 1, bar: 2, baz: 3}.slice(:foo, :bar)
          RUBY
        end

        it 'registers and corrects an offense when using `select` and calling `key.in?` method with dynamic symbol array' do
          expect_offense(<<~RUBY)
            {foo: 1, bar: 2, baz: 3}.select { |k, v| k.in?(%I[\#{foo} bar]) }
                                     ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use `slice(:"\#{foo}", :bar)` instead.
          RUBY

          expect_correction(<<~RUBY)
            {foo: 1, bar: 2, baz: 3}.slice(:"\#{foo}", :bar)
          RUBY
        end

        it 'registers and corrects an offense when using `select` and calling `key.in?` method with dynamic string array' do
          expect_offense(<<~RUBY)
            {foo: 1, bar: 2, baz: 3}.select { |k, v| k.in?(%W[\#{foo} bar]) }
                                     ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use `slice("\#{foo}", 'bar')` instead.
          RUBY

          expect_correction(<<~RUBY)
            {foo: 1, bar: 2, baz: 3}.slice("\#{foo}", 'bar')
          RUBY
        end

        it 'registers and corrects an offense when using `select` and calling `key.in?` method with variable' do
          expect_offense(<<~RUBY)
            array = %i[foo bar]
            {foo: 1, bar: 2, baz: 3}.select { |k, v| k.in?(array) }
                                     ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use `slice(*array)` instead.
          RUBY

          expect_correction(<<~RUBY)
            array = %i[foo bar]
            {foo: 1, bar: 2, baz: 3}.slice(*array)
          RUBY
        end

        it 'registers and corrects an offense when using `select` and calling `key.in?` method with method call' do
          expect_offense(<<~RUBY)
            {foo: 1, bar: 2, baz: 3}.select { |k, v| k.in?(array) }
                                     ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use `slice(*array)` instead.
          RUBY

          expect_correction(<<~RUBY)
            {foo: 1, bar: 2, baz: 3}.slice(*array)
          RUBY
        end

        it 'does not register an offense when using `select` and calling `!key.in?` method with symbol array' do
          expect_no_offenses(<<~RUBY)
            {foo: 1, bar: 2, baz: 3}.select { |k, v| !k.in?(%i[foo bar]) }
          RUBY
        end

        it 'does not register an offense when using `select` and calling `in?` method with key' do
          expect_no_offenses(<<~RUBY)
            {foo: 1, bar: 2, baz: 3}.select { |k, v| %i[foo bar].in?(k) }
          RUBY
        end

        it 'does not register an offense when using `select` and calling `in?` method with symbol array and second block value' do
          expect_no_offenses(<<~RUBY)
            {foo: 1, bar: 2, baz: 3}.select { |k, v| v.in?([1, 2]) }
          RUBY
        end

        it 'does not register an offense when using `select` with `in?` with an inclusive range argument' do
          expect_no_offenses(<<~RUBY)
            { foo: 1, bar: 2, baz: 3 }.select{ |k, v| k.in?(:baa..:bbb) }
          RUBY
        end

        it 'does not register an offense when using `select` with `in?` with an exclusive range argument' do
          expect_no_offenses(<<~RUBY)
            { foo: 1, bar: 2, baz: 3 }.select{ |k, v| k.in?(:baa...:bbb) }
          RUBY
        end

        it 'does not register an offense when using `select` with `in?` called on the key block variable' do
          expect_no_offenses(<<~RUBY)
            hash.select { |k, v| 'foo'.in?(k) }
          RUBY
        end

        it 'does not register an offense when using `select` with `in?` called on the value block variable' do
          expect_no_offenses(<<~RUBY)
            hash.select { |k, v| k.in?(v) }
          RUBY
        end

        it 'does not register an offense when using `reject` with `!in?` called on the key block variable' do
          expect_no_offenses(<<~RUBY)
            hash.reject { |k, v| !'foo'.in?(k) }
          RUBY
        end

        it 'does not register an offense when using `reject` with `!in?` called on the value block variable' do
          expect_no_offenses(<<~RUBY)
            hash.reject { |k, v| !k.in?(v) }
          RUBY
        end
      end

      context 'using `exclude?`' do
        it 'registers and corrects an offense when using `select` and calling `!exclude?` method with symbol array' do
          expect_offense(<<~RUBY)
            {foo: 1, bar: 2, baz: 3}.select { |k, v| !%i[foo bar].exclude?(k) }
                                     ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use `slice(:foo, :bar)` instead.
          RUBY

          expect_correction(<<~RUBY)
            {foo: 1, bar: 2, baz: 3}.slice(:foo, :bar)
          RUBY
        end

        it 'registers and corrects an offense when using safe navigation `select` and calling `!exclude?` method with symbol array' do
          expect_offense(<<~RUBY)
            {foo: 1, bar: 2, baz: 3}&.select { |k, v| !%i[foo bar].exclude?(k) }
                                      ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use `slice(:foo, :bar)` instead.
          RUBY

          expect_correction(<<~RUBY)
            {foo: 1, bar: 2, baz: 3}&.slice(:foo, :bar)
          RUBY
        end

        it 'registers and corrects an offense when using `reject` and calling `exclude?` method with symbol array' do
          expect_offense(<<~RUBY)
            {foo: 1, bar: 2, baz: 3}.reject { |k, v| %i[foo bar].exclude?(k) }
                                     ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use `slice(:foo, :bar)` instead.
          RUBY

          expect_correction(<<~RUBY)
            {foo: 1, bar: 2, baz: 3}.slice(:foo, :bar)
          RUBY
        end

        it 'does not register an offense when using `reject` and calling `!exclude?` method with symbol array' do
          expect_no_offenses(<<~RUBY)
            {foo: 1, bar: 2, baz: 3}.reject { |k, v| !%i[foo bar].exclude?(k) }
          RUBY
        end

        it 'registers and corrects an offense when using `filter` and calling `!exclude?` method with symbol array' do
          expect_offense(<<~RUBY)
            {foo: 1, bar: 2, baz: 3}.filter { |k, v| ![:foo, :bar].exclude?(k) }
                                     ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use `slice(:foo, :bar)` instead.
          RUBY

          expect_correction(<<~RUBY)
            {foo: 1, bar: 2, baz: 3}.slice(:foo, :bar)
          RUBY
        end

        it 'registers and corrects an offense when using `select` and calling `!exclude?` method with dynamic symbol array' do
          expect_offense(<<~RUBY)
            {foo: 1, bar: 2, baz: 3}.select { |k, v| !%I[\#{foo} bar].exclude?(k) }
                                     ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use `slice(:"\#{foo}", :bar)` instead.
          RUBY

          expect_correction(<<~RUBY)
            {foo: 1, bar: 2, baz: 3}.slice(:"\#{foo}", :bar)
          RUBY
        end

        it 'registers and corrects an offense when using `select` and calling `!exclude?` method with dynamic string array' do
          expect_offense(<<~RUBY)
            {foo: 1, bar: 2, baz: 3}.select { |k, v| !%W[\#{foo} bar].exclude?(k) }
                                     ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use `slice("\#{foo}", 'bar')` instead.
          RUBY

          expect_correction(<<~RUBY)
            {foo: 1, bar: 2, baz: 3}.slice("\#{foo}", 'bar')
          RUBY
        end

        it 'registers and corrects an offense when using `select` and calling `!exclude?` method with variable' do
          expect_offense(<<~RUBY)
            array = %i[foo bar]
            {foo: 1, bar: 2, baz: 3}.select { |k, v| !array.exclude?(k) }
                                     ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use `slice(*array)` instead.
          RUBY

          expect_correction(<<~RUBY)
            array = %i[foo bar]
            {foo: 1, bar: 2, baz: 3}.slice(*array)
          RUBY
        end

        it 'registers and corrects an offense when using `select` and calling `!exclude?` method with method call' do
          expect_offense(<<~RUBY)
            {foo: 1, bar: 2, baz: 3}.select { |k, v| !array.exclude?(k) }
                                     ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use `slice(*array)` instead.
          RUBY

          expect_correction(<<~RUBY)
            {foo: 1, bar: 2, baz: 3}.slice(*array)
          RUBY
        end

        it 'does not register an offense when using `select` and calling `exclude?` method with symbol array and second block value' do
          expect_no_offenses(<<~RUBY)
            {foo: 1, bar: 2, baz: 3}.select { |k, v| ![1, 2].exclude?(v) }
          RUBY
        end

        it 'does not register an offense when using `select` and calling `exclude?` method on a key' do
          expect_no_offenses(<<~RUBY)
            {foo: 1, bar: 2, baz: 3}.select { |k, v| k.exclude?('oo') }
          RUBY
        end

        it 'does not register an offense when using `select` and calling `!exclude?` method on a key' do
          expect_no_offenses(<<~RUBY)
            {foo: 1, bar: 2, baz: 3}.select { |k, v| !k.exclude?('oo') }
          RUBY
        end

        it 'does not register an offense when using `select` with `!exclude?` called on the key block variable' do
          expect_no_offenses(<<~RUBY)
            hash.select { |k, v| !k.exclude?('foo') }
          RUBY
        end

        it 'does not register an offense when using `select` with `!exclude?` called on the value block variable' do
          expect_no_offenses(<<~RUBY)
            hash.select { |k, v| !v.exclude?(k) }
          RUBY
        end

        it 'does not register an offense when using `reject` with `exclude?` called on the key block variable' do
          expect_no_offenses(<<~RUBY)
            hash.reject { |k, v| k.exclude?('foo') }
          RUBY
        end

        it 'does not register an offense when using `reject` with `exclude?` called on the value block variable' do
          expect_no_offenses(<<~RUBY)
            hash.reject { |k, v| v.exclude?(k) }
          RUBY
        end
      end

      it 'does not register an offense when using `select` and other than comparison by string and symbol using `==`' do
        expect_no_offenses(<<~RUBY)
          hash.select { |k, v| k == 0.0 }
        RUBY
      end

      it 'does not register an offense when using `reject` and other than comparison by string and symbol using `!=`' do
        expect_no_offenses(<<~RUBY)
          hash.reject { |k, v| k != 0.0 }
        RUBY
      end

      it 'does not register an offense when using `reject` and other than comparison by string and symbol using `==` with bang' do
        expect_no_offenses(<<~RUBY)
          hash.reject { |k, v| !(k == 0.0) }
        RUBY
      end

      it 'does not register an offense when using `select` and other than comparison by string and symbol using `!=` with bang' do
        expect_no_offenses(<<~RUBY)
          hash.select { |k, v| !(k != 0.0) }
        RUBY
      end

      it 'does not register an offense when using `delete_if` and comparing with `lvar == :sym`' do
        expect_no_offenses(<<~RUBY)
          {foo: 1, bar: 2, baz: 3}.delete_if { |k, v| k == :bar }
        RUBY
      end

      it 'does not register an offense when using `keep_if` and comparing with `lvar != :sym`' do
        expect_no_offenses(<<~RUBY)
          {foo: 1, bar: 2, baz: 3}.keep_if { |k, v| k != :bar }
        RUBY
      end

      it 'does not register an offense when comparing with hash value' do
        expect_no_offenses(<<~RUBY)
          {foo: 1, bar: 2, baz: 3}.select { |k, v| v.eql? :bar }
        RUBY
      end

      it 'does not register an offense when using more than two block arguments' do
        expect_no_offenses(<<~RUBY)
          {foo: 1, bar: 2, baz: 3}.select { |k, v, z| k == :bar }
        RUBY
      end

      it 'does not register an offense when calling `include?` method without a param' do
        expect_no_offenses(<<~RUBY)
          {foo: 1, bar: 2, baz: 3}.select { |k, v| %i[foo bar].include? }
        RUBY
      end
    end

    it 'does not register an offense when using `select` and comparing with `lvar != :key`' do
      expect_no_offenses(<<~RUBY)
        {foo: 1, bar: 2, baz: 3}.select { |k, v| k != :bar }
      RUBY
    end

    it 'does not register an offense when using `select` and comparing with `:key != lvar`' do
      expect_no_offenses(<<~RUBY)
        {foo: 1, bar: 2, baz: 3}.select { |k, v| :bar != key }
      RUBY
    end

    it 'does not register an offense when using `reject` and comparing with `lvar == :key`' do
      expect_no_offenses(<<~RUBY)
        {foo: 1, bar: 2, baz: 3}.reject { |k, v| k == :bar }
      RUBY
    end

    it 'does not register an offense when using `reject` and comparing with `:key == lvar`' do
      expect_no_offenses(<<~RUBY)
        {foo: 1, bar: 2, baz: 3}.reject { |k, v| :bar == key }
      RUBY
    end

    it 'does not register an offense when not using key block argument`' do
      expect_no_offenses(<<~RUBY)
        {foo: 1, bar: 2, baz: 3}.select { |k, v| do_something != :bar }
      RUBY
    end

    it 'does not register an offense when not using block`' do
      expect_no_offenses(<<~RUBY)
        {foo: 1, bar: 2, baz: 3}.select
      RUBY
    end

    it 'does not register an offense when using `Hash#slice`' do
      expect_no_offenses(<<~RUBY)
        {foo: 1, bar: 2, baz: 3}.slice(:bar)
      RUBY
    end
  end

  context 'Ruby 2.4 or lower', :ruby24, unsupported_on: :prism do
    it 'does not register an offense when using `select` and comparing with `lvar == :key`' do
      expect_no_offenses(<<~RUBY)
        {foo: 1, bar: 2, baz: 3}.select { |k, v| k == :bar }
      RUBY
    end

    it 'does not register an offense when using `select` and comparing with `:key == lvar`' do
      expect_no_offenses(<<~RUBY)
        {foo: 1, bar: 2, baz: 3}.select { |k, v| :bar == k }
      RUBY
    end

    it 'does not register an offense when using `reject` and comparing with `lvar != :key`' do
      expect_no_offenses(<<~RUBY)
        {foo: 1, bar: 2, baz: 3}.reject { |k, v| k != :bar }
      RUBY
    end

    it 'does not register an offense when using `reject` and comparing with `:key != lvar`' do
      expect_no_offenses(<<~RUBY)
        {foo: 1, bar: 2, baz: 3}.reject { |k, v| :bar != k }
      RUBY
    end
  end
end
