# frozen_string_literal: true

RSpec.describe RuboCop::Cop::Layout::HashAlignment, :config do
  let(:config) do
    RuboCop::Config.new(
      'Layout/HashAlignment' => default_cop_config.merge(cop_config),
      'Layout/ArgumentAlignment' => argument_alignment_config
    )
  end

  let(:default_cop_config) { { 'EnforcedHashRocketStyle' => 'key', 'EnforcedColonStyle' => 'key' } }
  let(:argument_alignment_config) { { 'EnforcedStyle' => 'with_first_argument' } }

  shared_examples 'not on separate lines' do
    it 'accepts single line hash' do
      expect_no_offenses('func(a: 0, bb: 1)')
    end

    it 'accepts several pairs per line' do
      expect_no_offenses(<<~RUBY)
        func(a: 1, bb: 2,
             ccc: 3, dddd: 4)
      RUBY
    end

    it "accepts pairs that don't start a line" do
      expect_no_offenses(<<~RUBY)
        render :json => {:a => messages,
                         :b => :json}, :status => 404
        def example
          a(
            b: :c,
            d: e(
              f: g
            ), h: :i)
        end
      RUBY
    end

    context 'when using hash value omission', :ruby31 do
      it 'accepts single line hash' do
        expect_no_offenses('func(a:, bb:)')
      end

      it 'accepts several pairs per line' do
        expect_no_offenses(<<~RUBY)
          func(a:, bb:,
               ccc:, dddd:)
        RUBY
      end

      it "accepts pairs that don't start a line" do
        expect_no_offenses(<<~RUBY)
          render :json => {a:,
                           b:}, :status => 404
          def example
            a(
              b:,
              c: d(
                e:
              ), f:)
          end
        RUBY
      end
    end
  end

  context 'always inspect last argument hash' do
    let(:cop_config) { { 'EnforcedLastArgumentHashStyle' => 'always_inspect' } }

    it 'registers an offense and corrects misaligned keys in implicit hash' do
      expect_offense(<<~RUBY)
        func(a: 0,
          b: 1)
          ^^^^ Align the keys of a hash literal if they span more than one line.
      RUBY

      expect_correction(<<~RUBY)
        func(a: 0,
             b: 1)
      RUBY
    end

    it 'registers an offense and corrects misaligned keys in explicit hash' do
      expect_offense(<<~RUBY)
        func({a: 0,
          b: 1})
          ^^^^ Align the keys of a hash literal if they span more than one line.
      RUBY

      expect_correction(<<~RUBY)
        func({a: 0,
              b: 1})
      RUBY
    end

    it 'registers an offense and corrects misaligned keys in implicit hash for super' do
      expect_offense(<<~RUBY)
        super(a: 0,
          b: 1)
          ^^^^ Align the keys of a hash literal if they span more than one line.
      RUBY

      expect_correction(<<~RUBY)
        super(a: 0,
              b: 1)
      RUBY
    end

    it 'registers an offense and corrects misaligned keys in explicit hash for super' do
      expect_offense(<<~RUBY)
        super({a: 0,
          b: 1})
          ^^^^ Align the keys of a hash literal if they span more than one line.
      RUBY

      expect_correction(<<~RUBY)
        super({a: 0,
               b: 1})
      RUBY
    end

    it 'registers an offense and corrects misaligned keys in implicit hash for yield' do
      expect_offense(<<~RUBY)
        yield(a: 0,
          b: 1)
          ^^^^ Align the keys of a hash literal if they span more than one line.
      RUBY

      expect_correction(<<~RUBY)
        yield(a: 0,
              b: 1)
      RUBY
    end

    it 'registers an offense and corrects misaligned keys in explicit hash for yield' do
      expect_offense(<<~RUBY)
        yield({a: 0,
          b: 1})
          ^^^^ Align the keys of a hash literal if they span more than one line.
      RUBY

      expect_correction(<<~RUBY)
        yield({a: 0,
               b: 1})
      RUBY
    end

    it 'registers an offense and corrects misaligned keys in implicit hash for safe navigation' do
      expect_offense(<<~RUBY)
        foo&.bar(a: 0,
          b: 1)
          ^^^^ Align the keys of a hash literal if they span more than one line.
      RUBY

      expect_correction(<<~RUBY)
        foo&.bar(a: 0,
                 b: 1)
      RUBY
    end

    it 'registers an offense and corrects misaligned keys in explicit hash for safe navigation' do
      expect_offense(<<~RUBY)
        foo&.bar({a: 0,
          b: 1})
          ^^^^ Align the keys of a hash literal if they span more than one line.
      RUBY

      expect_correction(<<~RUBY)
        foo&.bar({a: 0,
                  b: 1})
      RUBY
    end

    context 'when using hash value omission', :ruby31 do
      it 'registers an offense and corrects misaligned keys in implicit hash' do
        expect_offense(<<~RUBY)
          func(a:,
            b:)
            ^^ Align the keys of a hash literal if they span more than one line.
        RUBY

        expect_correction(<<~RUBY)
          func(a:,
               b:)
        RUBY
      end

      it 'registers an offense and corrects misaligned keys in explicit hash' do
        expect_offense(<<~RUBY)
          func({a:,
            b:})
            ^^ Align the keys of a hash literal if they span more than one line.
        RUBY

        expect_correction(<<~RUBY)
          func({a:,
                b:})
        RUBY
      end
    end
  end

  context 'when `EnforcedStyle: with_fixed_indentation` of `ArgumentAlignment`' do
    let(:argument_alignment_config) { { 'EnforcedStyle' => 'with_fixed_indentation' } }

    it 'registers and corrects an offense' do
      expect_offense(<<~RUBY)
        THINGS = {
          oh: :io,
            hi: 'neat'
            ^^^^^^^^^^ Align the keys of a hash literal if they span more than one line.
            }
      RUBY

      expect_correction(<<~RUBY)
        THINGS = {
          oh: :io,
          hi: 'neat'
            }
      RUBY
    end

    it 'registers and corrects an offense when using misaligned keyword arguments' do
      expect_offense(<<~RUBY)
        config.fog_credentials_as_kwargs(
          provider:              'AWS',
          ^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Align the keys of a hash literal if they span more than one line.
          aws_access_key_id:     ENV['S3_ACCESS_KEY'],
          ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Align the keys of a hash literal if they span more than one line.
          aws_secret_access_key: ENV['S3_SECRET'],
          region:                ENV['S3_REGION'],
          ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Align the keys of a hash literal if they span more than one line.
        )
      RUBY

      expect_correction(<<~RUBY)
        config.fog_credentials_as_kwargs(
          provider: 'AWS',
          aws_access_key_id: ENV['S3_ACCESS_KEY'],
          aws_secret_access_key: ENV['S3_SECRET'],
          region: ENV['S3_REGION'],
        )
      RUBY
    end

    context 'when using hash value omission', :ruby31 do
      it 'registers and corrects an offense' do
        expect_offense(<<~RUBY)
          THINGS = {
            oh:,
              hi:
              ^^^ Align the keys of a hash literal if they span more than one line.
              }
        RUBY

        expect_correction(<<~RUBY)
          THINGS = {
            oh:,
            hi:
              }
        RUBY
      end

      it 'does not register an offense when using aligned keyword arguments' do
        expect_no_offenses(<<~RUBY)
          config.fog_credentials_as_kwargs(
            provider:,
            aws_access_key_id:,
            aws_secret_access_key:,
            region:
          )
        RUBY
      end
    end

    it 'does not register an offense using aligned hash literal' do
      expect_no_offenses(<<~RUBY)
        {
          oh: :io,
          hi: 'neat'
        }
      RUBY
    end

    it 'does not register an offense for an empty hash literal' do
      expect_no_offenses(<<~RUBY)
        foo({})
      RUBY
    end

    it 'does not register an offense using aligned hash argument for `proc.()`' do
      expect_no_offenses(<<~RUBY)
        proc.(key: value)
      RUBY
    end

    it 'does not register an offense for a method with a positional argument' do
      expect_no_offenses(<<~RUBY)
        do_something(
          foo, baz: true,
          quux: false
        )
      RUBY
    end

    it 'does not register an offense for a method with a positional argument that spans multiple lines' do
      expect_no_offenses(<<~RUBY)
        do_something(
          foo(
            bar
          ), baz: true,
          quux: false
        )
      RUBY
    end

    it 'does not register an offense when a multiline hash starts on the same line as an implicit `call`' do
      expect_no_offenses(<<~RUBY)
        do_something.(foo: bar, baz: qux,
          quux: corge)
      RUBY
    end
  end

  context 'always ignore last argument hash' do
    let(:cop_config) { { 'EnforcedLastArgumentHashStyle' => 'always_ignore' } }

    it 'accepts misaligned keys in implicit hash' do
      expect_no_offenses(<<~RUBY)
        func(a: 0,
          b: 1)
      RUBY
    end

    it 'accepts misaligned keys in explicit hash' do
      expect_no_offenses(<<~RUBY)
        func({a: 0,
          b: 1})
      RUBY
    end

    it 'accepts misaligned keys in implicit hash for super' do
      expect_no_offenses(<<~RUBY)
        super(a: 0,
          b: 1)
      RUBY
    end

    it 'accepts misaligned keys in explicit hash for super' do
      expect_no_offenses(<<~RUBY)
        super({a: 0,
          b: 1})
      RUBY
    end

    it 'accepts misaligned keys in implicit hash for yield' do
      expect_no_offenses(<<~RUBY)
        yield(a: 0,
          b: 1)
      RUBY
    end

    it 'accepts misaligned keys in explicit hash for yield' do
      expect_no_offenses(<<~RUBY)
        yield({a: 0,
          b: 1})
      RUBY
    end

    it 'accepts misaligned keys in implicit hash for safe navigation' do
      expect_no_offenses(<<~RUBY)
        foo&.bar(a: 0,
          b: 1)
      RUBY
    end

    it 'accepts misaligned keys in explicit hash for safe navigation' do
      expect_no_offenses(<<~RUBY)
        foo&.bar({a: 0,
          b: 1})
      RUBY
    end
  end

  context 'ignore implicit last argument hash' do
    let(:cop_config) { { 'EnforcedLastArgumentHashStyle' => 'ignore_implicit' } }

    it 'accepts misaligned keys in implicit hash' do
      expect_no_offenses(<<~RUBY)
        func(a: 0,
          b: 1)
      RUBY
    end

    it 'registers an offense and corrects misaligned keys in explicit hash' do
      expect_offense(<<~RUBY)
        func({a: 0,
          b: 1})
          ^^^^ Align the keys of a hash literal if they span more than one line.
      RUBY

      expect_correction(<<~RUBY)
        func({a: 0,
              b: 1})
      RUBY
    end

    it 'accepts misaligned keys in implicit hash for super' do
      expect_no_offenses(<<~RUBY)
        super(a: 0,
          b: 1)
      RUBY
    end

    it 'registers an offense and corrects misaligned keys in explicit hash for super' do
      expect_offense(<<~RUBY)
        super({a: 0,
          b: 1})
          ^^^^ Align the keys of a hash literal if they span more than one line.
      RUBY

      expect_correction(<<~RUBY)
        super({a: 0,
               b: 1})
      RUBY
    end

    it 'accepts misaligned keys in implicit hash for yield' do
      expect_no_offenses(<<~RUBY)
        yield(a: 0,
          b: 1)
      RUBY
    end

    it 'registers an offense and corrects misaligned keys in explicit hash for yield' do
      expect_offense(<<~RUBY)
        yield({a: 0,
          b: 1})
          ^^^^ Align the keys of a hash literal if they span more than one line.
      RUBY

      expect_correction(<<~RUBY)
        yield({a: 0,
               b: 1})
      RUBY
    end

    it 'accepts misaligned keys in implicit hash for safe navigation' do
      expect_no_offenses(<<~RUBY)
        foo&.bar(a: 0,
          b: 1)
      RUBY
    end

    it 'registers an offense and corrects misaligned keys in explicit hash for safe navigation' do
      expect_offense(<<~RUBY)
        foo&.bar({a: 0,
          b: 1})
          ^^^^ Align the keys of a hash literal if they span more than one line.
      RUBY

      expect_correction(<<~RUBY)
        foo&.bar({a: 0,
                  b: 1})
      RUBY
    end
  end

  context 'ignore explicit last argument hash' do
    let(:cop_config) { { 'EnforcedLastArgumentHashStyle' => 'ignore_explicit' } }

    it 'registers an offense and corrects misaligned keys in implicit hash' do
      expect_offense(<<~RUBY)
        func(a: 0,
          b: 1)
          ^^^^ Align the keys of a hash literal if they span more than one line.
      RUBY

      expect_correction(<<~RUBY)
        func(a: 0,
             b: 1)
      RUBY
    end

    it 'accepts misaligned keys in explicit hash' do
      expect_no_offenses(<<~RUBY)
        func({a: 0,
          b: 1})
      RUBY
    end

    context 'when using hash value omission', :ruby31 do
      it 'registers an offense and corrects misaligned keys in implicit hash' do
        expect_offense(<<~RUBY)
          func(a:,
            b:)
            ^^ Align the keys of a hash literal if they span more than one line.
        RUBY

        expect_correction(<<~RUBY)
          func(a:,
               b:)
        RUBY
      end

      it 'accepts misaligned keys in explicit hash' do
        expect_no_offenses(<<~RUBY)
          func({a:,
            b:})
        RUBY
      end
    end

    it 'registers an offense and corrects misaligned keys in implicit hash for super' do
      expect_offense(<<~RUBY)
        super(a: 0,
          b: 1)
          ^^^^ Align the keys of a hash literal if they span more than one line.
      RUBY

      expect_correction(<<~RUBY)
        super(a: 0,
              b: 1)
      RUBY
    end

    it 'accepts misaligned keys in explicit hash for super' do
      expect_no_offenses(<<~RUBY)
        super({a: 0,
          b: 1})
      RUBY
    end

    it 'registers an offense and corrects misaligned keys in implicit hash for yield' do
      expect_offense(<<~RUBY)
        yield(a: 0,
          b: 1)
          ^^^^ Align the keys of a hash literal if they span more than one line.
      RUBY

      expect_correction(<<~RUBY)
        yield(a: 0,
              b: 1)
      RUBY
    end

    it 'accepts misaligned keys in explicit hash for yield' do
      expect_no_offenses(<<~RUBY)
        yield({a: 0,
          b: 1})
      RUBY
    end

    it 'registers an offense and corrects misaligned keys in implicit hash for safe navigation' do
      expect_offense(<<~RUBY)
        foo&.bar(a: 0,
          b: 1)
          ^^^^ Align the keys of a hash literal if they span more than one line.
      RUBY

      expect_correction(<<~RUBY)
        foo&.bar(a: 0,
                 b: 1)
      RUBY
    end

    it 'accepts misaligned keys in explicit hash for safe navigation' do
      expect_no_offenses(<<~RUBY)
        foo&.bar({a: 0,
          b: 1})
      RUBY
    end
  end

  context 'with default configuration' do
    it 'registers an offense and corrects misaligned hash keys' do
      expect_offense(<<~RUBY)
        hash1 = {
          a: 0,
           bb: 1
           ^^^^^ Align the keys of a hash literal if they span more than one line.
        }
        hash2 = {
          'ccc' => 2,
         'dddd'  =>  2
         ^^^^^^^^^^^^^ Align the keys of a hash literal if they span more than one line.
        }
      RUBY

      expect_correction(<<~RUBY)
        hash1 = {
          a: 0,
          bb: 1
        }
        hash2 = {
          'ccc' => 2,
          'dddd' => 2
        }
      RUBY
    end

    it 'registers an offense and corrects misaligned mixed multiline hash keys' do
      expect_offense(<<~RUBY)
        hash = { a: 1, b: 2,
                c: 3 }
                ^^^^ Align the keys of a hash literal if they span more than one line.
      RUBY

      expect_correction(<<~RUBY)
        hash = { a: 1, b: 2,
                 c: 3 }
      RUBY
    end

    it 'accepts left-aligned hash keys with single spaces' do
      expect_no_offenses(<<~RUBY)
        hash1 = {
          aa: 0,
          b: 1,
        }
        hash2 = {
          :a => 0,
          :bb => 1
        }
        hash3 = {
          'a' => 0,
          'bb' => 1
        }
      RUBY
    end

    it 'registers an offense and corrects zero or multiple spaces' do
      expect_offense(<<~RUBY)
        hash1 = {
          a:   0,
          ^^^^^^ Align the keys of a hash literal if they span more than one line.
          bb:1,
          ^^^^ Align the keys of a hash literal if they span more than one line.
        }
        hash2 = {
          'ccc'=> 2,
          ^^^^^^^^^ Align the keys of a hash literal if they span more than one line.
          'dddd' =>  3
          ^^^^^^^^^^^^ Align the keys of a hash literal if they span more than one line.
        }
      RUBY

      expect_correction(<<~RUBY)
        hash1 = {
          a: 0,
          bb: 1,
        }
        hash2 = {
          'ccc' => 2,
          'dddd' => 3
        }
      RUBY
    end

    it 'registers an offense and corrects separator alignment' do
      expect_offense(<<~RUBY)
        hash = {
            'a' => 0,
          'bbb' => 1
          ^^^^^^^^^^ Align the keys of a hash literal if they span more than one line.
        }
      RUBY

      expect_correction(<<~RUBY)
        hash = {
            'a' => 0,
            'bbb' => 1
        }
      RUBY
    end

    it 'registers an offense and corrects table alignment' do
      expect_offense(<<~RUBY)
        hash = {
          'a'   => 0,
          ^^^^^^^^^^ Align the keys of a hash literal if they span more than one line.
          'bbb' => 1
        }
      RUBY

      expect_correction(<<~RUBY)
        hash = {
          'a' => 0,
          'bbb' => 1
        }
      RUBY
    end

    it 'registers an offense and corrects multiline value starts in wrong place' do
      expect_offense(<<~RUBY)
        hash = {
          'a' =>  (
          ^^^^^^^^^ Align the keys of a hash literal if they span more than one line.
            ),
          'bbb' => 1
        }
      RUBY

      expect_correction(<<~RUBY)
        hash = {
          'a' => (
            ),
          'bbb' => 1
        }
      RUBY
    end

    it 'does not register an offense when value starts on next line' do
      expect_no_offenses(<<~RUBY)
        hash = {
          'a' =>
            0,
          'bbb' => 1
        }
      RUBY
    end

    context 'with implicit hash as last argument' do
      it 'registers an offense and corrects misaligned hash keys' do
        expect_offense(<<~RUBY)
          func(a: 0,
            b: 1)
            ^^^^ Align the keys of a hash literal if they span more than one line.
        RUBY

        expect_correction(<<~RUBY)
          func(a: 0,
               b: 1)
        RUBY
      end

      it 'registers an offense and corrects right alignment of keys' do
        expect_offense(<<~RUBY)
          func(a: 0,
             bbb: 1)
             ^^^^^^ Align the keys of a hash literal if they span more than one line.
        RUBY

        expect_correction(<<~RUBY)
          func(a: 0,
               bbb: 1)
        RUBY
      end

      it 'accepts aligned hash keys' do
        expect_no_offenses(<<~RUBY)
          func(a: 0,
               b: 1)
        RUBY
      end

      it 'accepts an empty hash' do
        expect_no_offenses('h = {}')
      end
    end

    it 'registers an offense and corrects mixed hash styles' do
      expect_offense(<<~RUBY)
        hash1 = { a: 0,
             bb: 1,
             ^^^^^ Align the keys of a hash literal if they span more than one line.
                   ccc: 2 }
                   ^^^^^^ Align the keys of a hash literal if they span more than one line.
        hash2 = { :a   => 0,
                  ^^^^^^^^^ Align the keys of a hash literal if they span more than one line.
          :bb  => 1,
          ^^^^^^^^^ Align the keys of a hash literal if they span more than one line.
                    :ccc  =>2 }
                    ^^^^^^^^^ Align the keys of a hash literal if they span more than one line.
        hash3 = { 'a'   =>   0,
                  ^^^^^^^^^^^^ Align the keys of a hash literal if they span more than one line.
                       'bb'  => 1,
                       ^^^^^^^^^^ Align the keys of a hash literal if they span more than one line.
            'ccc'  =>2 }
            ^^^^^^^^^^ Align the keys of a hash literal if they span more than one line.
      RUBY

      expect_correction(<<~RUBY)
        hash1 = { a: 0,
                  bb: 1,
                  ccc: 2 }
        hash2 = { :a => 0,
                  :bb => 1,
                  :ccc => 2 }
        hash3 = { 'a' => 0,
                  'bb' => 1,
                  'ccc' => 2 }
      RUBY
    end

    it 'registers an offense and corrects alignment when using double splat in an explicit hash' do
      expect_offense(<<~RUBY)
        Hash(foo: 'bar',
               **extra_params
               ^^^^^^^^^^^^^^ Align keyword splats with the rest of the hash if it spans more than one line.
        )
      RUBY

      expect_correction(<<~RUBY)
        Hash(foo: 'bar',
             **extra_params
        )
      RUBY
    end

    it 'registers an offense and corrects alignment when using double splat in braces' do
      expect_offense(<<~RUBY)
        {foo: 'bar',
               **extra_params
               ^^^^^^^^^^^^^^ Align keyword splats with the rest of the hash if it spans more than one line.
        }
      RUBY

      expect_correction(<<~RUBY)
        {foo: 'bar',
         **extra_params
        }
      RUBY
    end
  end

  it_behaves_like 'not on separate lines'

  context 'when a value starts on the line below its key' do
    let(:cop_config) do
      {
        'EnforcedHashRocketStyle' => 'separator',
        'EnforcedColonStyle' => 'separator',
        'EnforcedLastArgumentHashStyle' => 'always_inspect'
      }
    end

    it 'does not register an offense for a hash rocket pair' do
      expect_no_offenses(<<~RUBY)
        f("aaaa" =>
             foo,
          "b" => 2)
      RUBY
    end

    it 'does not register an offense for a colon pair' do
      expect_no_offenses(<<~RUBY)
        f(aaaa:
             foo,
          b: 2)
      RUBY
    end

    it 'still checks a hash whose values all start on their key\'s line' do
      expect_offense(<<~RUBY)
        f("aaaa" => foo,
          "b" => 2)
          ^^^^^^^^ Align the separators of a hash literal if they span more than one line.
      RUBY

      expect_correction(<<~RUBY)
        f("aaaa" => foo,
             "b" => 2)
      RUBY
    end
  end

  context 'when a later key is too wide to right-align with the first key' do
    let(:cop_config) do
      {
        'EnforcedHashRocketStyle' => 'separator',
        'EnforcedColonStyle' => 'separator',
        'EnforcedLastArgumentHashStyle' => 'always_inspect'
      }
    end

    it 'does not register an offense for a hash rocket pair' do
      expect_no_offenses(<<~RUBY)
        f(
          'short'                   => a,
          'considerably_longer_key' => b
        )
      RUBY
    end

    it 'does not register an offense for a colon pair' do
      expect_no_offenses(<<~RUBY)
        f(
          short: a,
          considerably_longer_key: b
        )
      RUBY
    end

    it 'still corrects pairs that can be right-aligned' do
      expect_offense(<<~RUBY)
        f(
          'short'                   => a,
          'tiny'                    => b,
          ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Align the separators of a hash literal if they span more than one line.
          'considerably_longer_key' => c
        )
      RUBY

      expect_correction(<<~RUBY)
        f(
          'short'                   => a,
           'tiny'                   => b,
          'considerably_longer_key' => c
        )
      RUBY
    end

    context 'when the first pair has extra spacing after its separator' do
      it 'aligns the value one space after the separator instead of copying the extra spacing' do
        expect_offense(<<~RUBY)
          f(
            'a' =>  1,
            'bb' => 2
            ^^^^^^^^^ Align the separators of a hash literal if they span more than one line.
          )
        RUBY

        expect_correction(<<~RUBY)
          f(
            'a' =>  1,
           'bb' => 2
          )
        RUBY
      end

      it 'aligns a colon pair value one space after the colon' do
        expect_offense(<<~RUBY)
          f(
            a:  1,
            bb: 2
            ^^^^^ Align the separators of a hash literal if they span more than one line.
          )
        RUBY

        expect_correction(<<~RUBY)
          f(
            a:  1,
           bb: 2
          )
        RUBY
      end
    end

    context 'with multiple preferred(key and separator) alignment configuration' do
      let(:cop_config) do
        {
          'EnforcedHashRocketStyle' => %w[key separator],
          'EnforcedColonStyle' => %w[key separator]
        }
      end

      it 'registers an offense and corrects misaligned keys' do
        expect_offense(<<~RUBY)
          {
            'short' => a,
              'considerably_longer_key' => b
              ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Align the keys of a hash literal if they span more than one line.
          }
        RUBY

        expect_correction(<<~RUBY)
          {
            'short' => a,
            'considerably_longer_key' => b
          }
        RUBY
      end

      it 'accepts keys aligned by the key style' do
        expect_no_offenses(<<~RUBY)
          {
            'short' => a,
            'considerably_longer_key' => b
          }
        RUBY
      end
    end
  end

  context 'when the first pair omits its value', :ruby31 do
    let(:cop_config) { { 'EnforcedColonStyle' => 'separator' } }

    it 'does not register an offense' do
      expect_no_offenses(<<~RUBY)
        f(
          aa:,
          b: nil
        )
      RUBY
    end

    it 'still checks a hash whose first pair has a value' do
      expect_offense(<<~RUBY)
        f(
          aaa: nil,
          bb:
          ^^^ Align the separators of a hash literal if they span more than one line.
        )
      RUBY

      expect_correction(<<~RUBY)
        f(
          aaa: nil,
           bb:
        )
      RUBY
    end
  end

  context 'when a later pair omits its value', :ruby31 do
    let(:cop_config) do
      { 'EnforcedHashRocketStyle' => 'table', 'EnforcedColonStyle' => 'separator' }
    end

    it 'does not shift the key past the start of its line' do
      expect_no_offenses(<<~RUBY)
        f(
          a: "x",
          bbbbb:,
          c: 1
        )
      RUBY
    end
  end

  context 'with table alignment configuration' do
    let(:cop_config) do
      {
        'EnforcedHashRocketStyle' => 'table',
        'EnforcedColonStyle' => 'table'
      }
    end

    it_behaves_like 'not on separate lines'

    it 'accepts aligned hash keys and values' do
      expect_no_offenses(<<~RUBY)
        hash1 = {
          'a'   => 0,
          'bbb' => 1
        }
        hash2 = {
          a:   0,
          bbb: 1
        }
      RUBY
    end

    it 'accepts an empty hash' do
      expect_no_offenses('h = {}')
    end

    it 'registers an offense and corrects an implicit last argument hash with a continued line' do
      expect_offense(<<~RUBY)
        def foo
          puts('test', a: 1, b: 2,
        c: 3)
        ^^^^ Align the keys of a hash literal if they span more than one line.
        end
      RUBY

      expect_correction(<<~RUBY)
        def foo
          puts('test', a: 1, b: 2,
                       c: 3)
        end
      RUBY
    end

    it 'registers an offense and corrects when a continued line has multiple pairs' do
      expect_offense(<<~RUBY)
        foo(a: 1, bb: 2,
        c: 3, dddd: 4)
        ^^^^ Align the keys of a hash literal if they span more than one line.
      RUBY

      expect_correction(<<~RUBY)
        foo(a: 1, bb: 2,
            c: 3, dddd: 4)
      RUBY
    end

    it 'registers offenses and corrects multiple continued lines' do
      expect_offense(<<~RUBY)
        foo(a: 1, bb: 2,
        c: 3,
        ^^^^ Align the keys of a hash literal if they span more than one line.
        dddd: 4)
        ^^^^^^^ Align the keys of a hash literal if they span more than one line.
      RUBY

      expect_correction(<<~RUBY)
        foo(a: 1, bb: 2,
            c: 3,
            dddd: 4)
      RUBY
    end

    it 'registers an offense and corrects hash rocket syntax with continued line under table style' do
      expect_offense(<<~RUBY)
        puts('test', :a => 1, :b => 2,
        :c => 3)
        ^^^^^^^ Align the keys of a hash literal if they span more than one line.
      RUBY

      expect_correction(<<~RUBY)
        puts('test', :a => 1, :b => 2,
                     :c => 3)
      RUBY
    end

    it 'registers an offense for unparenthesized method call with multi-pair first line' do
      expect_offense(<<~RUBY)
        some_method a: 1, b: 2,
        c: 3
        ^^^^ Align the keys of a hash literal if they span more than one line.
      RUBY

      expect_correction(<<~RUBY)
        some_method a: 1, b: 2,
                    c: 3
      RUBY
    end

    it 'accepts an implicit last argument hash with a continued line aligned with the first key' do
      expect_no_offenses(<<~RUBY)
        def foo
          puts('test', a: 1, b: 2,
                       c: 3)
        end
      RUBY
    end

    it 'registers an offense and corrects a hash literal with several pairs on each line' do
      expect_offense(<<~RUBY)
        h = {
          a: 1, b: 2,
            c: 3, d: 4
            ^^^^ Align the keys of a hash literal if they span more than one line.
        }
      RUBY

      expect_correction(<<~RUBY)
        h = {
          a: 1, b: 2,
          c: 3, d: 4
        }
      RUBY
    end

    it 'registers an offense and corrects a hash literal with several pairs on the opening brace line' do
      expect_offense(<<~RUBY)
        h = { a: 1, b: 2,
          c: 3, d: 4 }
          ^^^^ Align the keys of a hash literal if they span more than one line.
      RUBY

      expect_correction(<<~RUBY)
        h = { a: 1, b: 2,
              c: 3, d: 4 }
      RUBY
    end

    it 'accepts a hash literal with several pairs on each line aligned with the first key' do
      expect_no_offenses(<<~RUBY)
        h = {
          a: 1, b: 2,
          c: 3, d: 4
        }
      RUBY
    end

    it 'registers an offense and corrects a keyword splat on a continued line' do
      expect_offense(<<~RUBY)
        baz(a: 1, b: 2,
          **opts)
          ^^^^^^ Align keyword splats with the rest of the hash if it spans more than one line.
      RUBY

      expect_correction(<<~RUBY)
        baz(a: 1, b: 2,
            **opts)
      RUBY
    end

    it 'registers an offense and corrects a keyword splat followed by a pair on a continued line' do
      expect_offense(<<~RUBY)
        baz(a: 1, b: 2,
          **opts, c: 3)
          ^^^^^^ Align keyword splats with the rest of the hash if it spans more than one line.
      RUBY

      expect_correction(<<~RUBY)
        baz(a: 1, b: 2,
            **opts, c: 3)
      RUBY
    end

    it 'registers offenses and corrects multiple keyword splats on continued lines' do
      expect_offense(<<~RUBY)
        baz(a: 1, b: 2,
          **opts,
          ^^^^^^ Align keyword splats with the rest of the hash if it spans more than one line.
             **other)
             ^^^^^^^ Align keyword splats with the rest of the hash if it spans more than one line.
      RUBY

      expect_correction(<<~RUBY)
        baz(a: 1, b: 2,
            **opts,
            **other)
      RUBY
    end

    it 'registers an offense and corrects a keyword splat on a continued line after a leading keyword splat' do
      expect_offense(<<~RUBY)
        baz(**opts, a: 1, b: 2,
          **other)
          ^^^^^^^ Align keyword splats with the rest of the hash if it spans more than one line.
      RUBY

      expect_correction(<<~RUBY)
        baz(**opts, a: 1, b: 2,
                    **other)
      RUBY
    end

    it 'registers an offense and corrects a keyword splat on a continued line with hash rockets' do
      expect_offense(<<~RUBY)
        baz :a => 1, :b => 2,
          **opts
          ^^^^^^ Align keyword splats with the rest of the hash if it spans more than one line.
      RUBY

      expect_correction(<<~RUBY)
        baz :a => 1, :b => 2,
            **opts
      RUBY
    end

    it 'accepts a keyword splat on a continued line aligned with the first key' do
      expect_no_offenses(<<~RUBY)
        baz(a: 1, b: 2,
            **opts)
      RUBY
    end

    context 'when using hash value omission', :ruby31 do
      it 'accepts aligned hash keys and values' do
        expect_no_offenses(<<~RUBY)
          hash1 = {
            'a'   => 0,
            'bbb' => 1
          }
          hash2 = {
            a:   0,
            bbb: 1,
            ccc:
          }
        RUBY
      end
    end

    it 'accepts a multiline array of single line hashes' do
      expect_no_offenses(<<~RUBY)
        def self.scenarios_order
            [
              { before:   %w( l k ) },
              { ending:   %w( m l ) },
              { starting: %w( m n ) },
              { after:    %w( n o ) }
            ]
          end
      RUBY
    end

    it 'accepts a hash rocket pair whose key spans multiple lines' do
      expect_no_offenses(<<~RUBY)
        delegate [
          :allow_network_access!,
          :deny_network_access!,
          :network_access_allowed?,
        ] => :"self.class"
      RUBY
    end

    it 'registers an offense and corrects a hash rocket pair whose key spans multiple ' \
       'lines to align it with the other, single-line-keyed pairs' do
      expect_offense(<<~RUBY)
        hash = {
          'short' => 1,
          [
          ^ Align the keys and values of a hash literal if they span more than one line.
            :a,
            :b,
          ] => :val,
          'x' => 2,
          ^^^^^^^^ Align the keys and values of a hash literal if they span more than one line.
        }
      RUBY

      expect_correction(<<~RUBY)
        hash = {
          'short' => 1,
          [
            :a,
            :b,
          ]       => :val,
          'x'     => 2,
        }
      RUBY
    end

    it 'aligns the other pairs to a multiline key instead of corrupting it, when the ' \
       'multiline key\'s last line has content close to the operator' do
      expect_offense(<<~RUBY)
        hash = {
          'short' => 1,
          ^^^^^^^^^^^^ Align the keys and values of a hash literal if they span more than one line.
          [ :a,
            :a_very_long_hash_key, ] => :val,
          'x'     => 2,
          ^^^^^^^^^^^^ Align the keys and values of a hash literal if they span more than one line.
        }
      RUBY

      expect_correction(<<~RUBY)
        hash = {
          'short'                    => 1,
          [ :a,
            :a_very_long_hash_key, ] => :val,
          'x'                        => 2,
        }
      RUBY
    end

    it 'registers an offense and corrects a multiline key\'s separator when it has ' \
       'excess whitespace' do
      expect_offense(<<~RUBY)
        hash = {
          'short' => 1,
          [
          ^ Align the keys and values of a hash literal if they span more than one line.
            :a,
          ]         => :val,
          'x'     => 2,
        }
      RUBY

      expect_correction(<<~RUBY)
        hash = {
          'short' => 1,
          [
            :a,
          ]       => :val,
          'x'     => 2,
        }
      RUBY
    end

    it 'registers an offense and corrects a misaligned key spanning multiple lines without moving its separator' do
      expect_offense(<<~RUBY)
        hash = {
          a => 1,
          ^^^^^^ Align the keys and values of a hash literal if they span more than one line.
        [:b,
        ^^^^ Align the keys and values of a hash literal if they span more than one line.
         :c] => 2
        }
      RUBY

      expect_correction(<<~RUBY)
        hash = {
          a  => 1,
          [:b,
         :c] => 2
        }
      RUBY
    end

    it 'accepts a multiline hash with no single-line keys' do
      expect_no_offenses(<<~RUBY)
        hash = {
          [
            :a,
          ] => 1,
          [
            :b,
          ] => 2,
        }
      RUBY
    end

    it 'accepts hashes that use different separators' do
      expect_no_offenses(<<~RUBY)
        hash = {
          a: 1,
          'bbb' => 2
        }
      RUBY
    end

    it 'accepts hashes that use different separators and double splats' do
      expect_no_offenses(<<~RUBY)
        hash = {
          a: 1,
          'bbb' => 2,
          **foo
        }
      RUBY
    end

    it 'accepts a symbol only hash followed by a keyword splat' do
      expect_no_offenses(<<~RUBY)
        hash = {
          a: 1,
          **kw
        }
      RUBY
    end

    it 'accepts a keyword splat only hash' do
      expect_no_offenses(<<~RUBY)
        hash = {
          **kw
        }
      RUBY
    end

    it 'registers an offense for misaligned hash values' do
      expect_offense(<<~RUBY)
        hash1 = {
          'a'   =>  0,
          ^^^^^^^^^^^ Align the keys and values of a hash literal if they span more than one line.
          'bbb' => 1
        }
        hash2 = {
          a:   0,
          bbb:1
          ^^^^^ Align the keys and values of a hash literal if they span more than one line.
        }
      RUBY

      expect_correction(<<~RUBY)
        hash1 = {
          'a'   => 0,
          'bbb' => 1
        }
        hash2 = {
          a:   0,
          bbb: 1
        }
      RUBY
    end

    it 'registers an offense and corrects for misaligned hash keys' do
      expect_offense(<<~RUBY)
        hash1 = {
          'a'   =>  0,
          ^^^^^^^^^^^ Align the keys and values of a hash literal if they span more than one line.
         'bbb'  =>  1
         ^^^^^^^^^^^^ Align the keys and values of a hash literal if they span more than one line.
        }
        hash2 = {
           a:  0,
           ^^^^^ Align the keys and values of a hash literal if they span more than one line.
          bbb: 1
          ^^^^^^ Align the keys and values of a hash literal if they span more than one line.
        }
      RUBY

      expect_correction(<<~RUBY)
        hash1 = {
          'a'   => 0,
          'bbb' => 1
        }
        hash2 = {
           a:   0,
           bbb: 1
        }
      RUBY
    end

    it 'registers an offense and corrects misaligned hash rockets' do
      expect_offense(<<~RUBY)
        hash = {
          'a'   => 0,
          'bbb'  => 1
          ^^^^^^^^^^^ Align the keys and values of a hash literal if they span more than one line.
        }
      RUBY

      expect_correction(<<~RUBY)
        hash = {
          'a'   => 0,
          'bbb' => 1
        }
      RUBY
    end
  end

  context 'with table+separator alignment configuration' do
    let(:cop_config) do
      {
        'EnforcedHashRocketStyle' => 'table',
        'EnforcedColonStyle' => 'separator'
      }
    end

    it 'accepts a single method argument entry with colon' do
      expect_no_offenses('merge(parent: nil)')
    end
  end

  context 'with invalid configuration' do
    let(:cop_config) { { 'EnforcedHashRocketStyle' => 'junk', 'EnforcedColonStyle' => 'junk' } }

    it 'fails' do
      expect do
        expect_offense(<<~RUBY)
          hash = {
            a: 0,
            bb: 1
          }
        RUBY
      end.to raise_error(RuntimeError)
    end
  end

  context 'with separator alignment configuration' do
    let(:cop_config) do
      {
        'EnforcedHashRocketStyle' => 'separator',
        'EnforcedColonStyle' => 'separator'
      }
    end

    it 'registers an offense and corrects a keyword splat on a continued line of an implicit hash' do
      expect_offense(<<~RUBY)
        baz(a: 1, b: 2,
          **opts)
          ^^^^^^ Align keyword splats with the rest of the hash if it spans more than one line.
      RUBY

      expect_correction(<<~RUBY)
        baz(a: 1, b: 2,
            **opts)
      RUBY
    end

    it 'accepts a pair on a continued line of an implicit hash with several pairs on the first line' do
      expect_no_offenses(<<~RUBY)
        baz(a: 1, b: 2,
          c: 3)
      RUBY
    end

    it 'accepts aligned hash keys' do
      expect_no_offenses(<<~RUBY)
        hash1 = {
            a: 0,
          bbb: 1
        }
        hash2 = {
            'a' => 0,
          'bbb' => 1
        }
      RUBY
    end

    context 'when using hash value omission', :ruby31 do
      it 'accepts aligned hash keys' do
        expect_no_offenses(<<~RUBY)
          hash1 = {
              a: 0,
            bbb: 1,
            ccc:
          }
          hash2 = {
              'a' => 0,
            'bbb' => 1
          }
        RUBY
      end

      it 'registers an offense and corrects mixed indentation and spacing' do
        expect_offense(<<~RUBY)
          hash1 = { a: 0,
               bb:,
               ^^^ Align the separators of a hash literal if they span more than one line.
                     ccc: 2 }
                     ^^^^^^ Align the separators of a hash literal if they span more than one line.
        RUBY

        expect_correction(<<~RUBY)
          hash1 = { a: 0,
                   bb:,
                  ccc: 2 }
        RUBY
      end
    end

    it 'accepts an empty hash' do
      expect_no_offenses('h = {}')
    end

    it 'accepts values one space after aligned separators even when the first pair has extra ' \
       'spacing' do
      expect_no_offenses(<<~RUBY)
        hash = {
            'a' =>  0,
          'bbb' => 1
        }
      RUBY
    end

    it 'registers an offense and corrects misaligned hash rockets' do
      expect_offense(<<~RUBY)
        hash = {
            'a'  => 0,
          'bbb' =>  1
          ^^^^^^^^^^^ Align the separators of a hash literal if they span more than one line.
        }
      RUBY

      expect_correction(<<~RUBY)
        hash = {
            'a'  => 0,
          'bbb'  => 1
        }
      RUBY
    end

    it 'does not register an offense for a key spanning multiple lines' do
      expect_no_offenses(<<~RUBY)
        {
          foo => 1,
          [
            bar,
            baz
          ] => 2,
          qux => 3
        }
      RUBY
    end

    it 'registers an offense and corrects single line keys when another key spans multiple lines' do
      expect_offense(<<~RUBY)
        {
          foo => 1,
          [
            bar,
            baz
          ] => 2,
          quux => 3
          ^^^^^^^^^ Align the separators of a hash literal if they span more than one line.
        }
      RUBY

      expect_correction(<<~RUBY)
        {
          foo => 1,
          [
            bar,
            baz
          ] => 2,
         quux => 3
        }
      RUBY
    end

    it 'does not register an offense when the first key spans multiple lines' do
      expect_no_offenses(<<~RUBY)
        {
          [
            bar,
            baz
          ] => 2,
          foo => 1,
          quux => 3
        }
      RUBY
    end

    it 'accepts hashes with different separators' do
      expect_no_offenses(<<~RUBY)
        {a: 1,
          'b' => 2,
           **params}
      RUBY
    end

    it_behaves_like 'not on separate lines'

    it 'registers an offense and corrects mixed indentation and spacing' do
      expect_offense(<<~RUBY)
        hash1 = { a: 0,
             bb:    1,
             ^^^^^^^^ Align the separators of a hash literal if they span more than one line.
                   ccc: 2 }
                   ^^^^^^ Align the separators of a hash literal if they span more than one line.
        hash2 = { a => 0,
             bb =>    1,
             ^^^^^^^^^^ Align the separators of a hash literal if they span more than one line.
                   ccc  =>2 }
                   ^^^^^^^^ Align the separators of a hash literal if they span more than one line.
      RUBY

      expect_correction(<<~RUBY)
        hash1 = { a: 0,
                 bb: 1,
                ccc: 2 }
        hash2 = { a => 0,
                 bb => 1,
                ccc => 2 }
      RUBY
    end

    it "doesn't break code by moving long keys too far left" do
      # regression test; see GH issue 2582
      expect_no_offenses(<<~RUBY)
        {
          sjtjo: sjtjo,
          too_ono_ilitjion_tofotono_o: too_ono_ilitjion_tofotono_o,
        }
      RUBY
    end

    it 'does not register an offense when a pair follows a double splat on the same line' do
      expect_no_offenses(<<~RUBY)
        x = { **a, b: 1,
              **c, dd: 2 }
      RUBY
    end
  end

  context 'with multiple preferred(key and table) alignment configuration' do
    let(:cop_config) do
      {
        'EnforcedHashRocketStyle' => %w[key table],
        'EnforcedColonStyle' => %w[key table]
      }
    end

    it 'accepts aligned hash keys, by keys' do
      expect_no_offenses(<<~RUBY)
        hash1 = {
          a: 0,
          bbb: 1
        }
        hash2 = {
          'a' => 0,
          'bbb' => 1
        }
      RUBY
    end

    it 'accepts aligned hash keys, by table' do
      expect_no_offenses(<<~RUBY)
        hash1 = {
          a:   0,
          bbb: 1
        }
        hash2 = {
          'a'   => 0,
          'bbb' => 1
        }
      RUBY
    end

    it 'accepts aligned hash keys, by both' do
      expect_no_offenses(<<~RUBY)
        hash1 = {
          a:   0,
          bbb: 1
        }
        hash2 = {
          a: 0,
          bbb: 1
        }

        hash3 = {
          'a'   => 0,
          'bbb' => 1
        }
        hash4 = {
          'a' => 0,
          'bbb' => 1
        }
      RUBY
    end

    it 'accepts aligned hash keys with mixed hash style' do
      expect_no_offenses(<<~RUBY)
        headers = {
          "Content-Type" => 0,
          Authorization: 1
        }
      RUBY
    end

    it 'accepts an empty hash' do
      expect_no_offenses('h = {}')
    end

    it 'registers an offense and corrects misaligned hash values' do
      expect_offense(<<~RUBY)
        hash = {
            'a' =>  0,
            ^^^^^^^^^ Align the keys of a hash literal if they span more than one line.
          'bbb' => 1
          ^^^^^^^^^^ Align the keys of a hash literal if they span more than one line.
        }
      RUBY

      expect_correction(<<~RUBY)
        hash = {
            'a' => 0,
            'bbb' => 1
        }
      RUBY
    end

    it 'registers an offense and corrects misaligned hash values, ' \
       'prefer table when least offenses' do
      expect_offense(<<~RUBY)
        hash = {
          'abcdefg' => 0,
          'abcdef'  => 0,
          'gijk'    => 0,
          'a'       => 0,
          'b' => 1,
          ^^^^^^^^ Align the keys and values of a hash literal if they span more than one line.
                'c' => 1
                ^^^^^^^^ Align the keys and values of a hash literal if they span more than one line.
        }
      RUBY

      expect_correction(<<~RUBY)
        hash = {
          'abcdefg' => 0,
          'abcdef'  => 0,
          'gijk'    => 0,
          'a'       => 0,
          'b' => 1,
          'c' => 1
        }
      RUBY
    end

    it 'registers an offense and corrects misaligned hash values, prefer key when least offenses' do
      expect_offense(<<~RUBY)
        hash = {
          'abcdefg' => 0,
          'abcdef'  => 0,
          ^^^^^^^^^^^^^^ Align the keys of a hash literal if they span more than one line.
          'gijk' => 0,
          'a' => 0,
          'b' => 1,
                'c' => 1
                ^^^^^^^^ Align the keys of a hash literal if they span more than one line.
        }
      RUBY

      expect_correction(<<~RUBY)
        hash = {
          'abcdefg' => 0,
          'abcdef' => 0,
          'gijk' => 0,
          'a' => 0,
          'b' => 1,
          'c' => 1
        }
      RUBY
    end

    it 'registers an offense and corrects misaligned hash keys with mixed hash style' do
      expect_offense(<<~RUBY)
        headers = {
          "Content-Type" => 0,
           Authorization: 1
           ^^^^^^^^^^^^^^^^ Align the keys of a hash literal if they span more than one line.
        }
      RUBY

      expect_correction(<<~RUBY)
        headers = {
          "Content-Type" => 0,
          Authorization: 1
        }
      RUBY
    end

    it 'registers an offense and corrects misaligned hash values, works separate for each hash' do
      expect_offense(<<~RUBY)
        hash = {
          'abcdefg' => 0,
          'abcdef'  => 0,
          ^^^^^^^^^^^^^^ Align the keys of a hash literal if they span more than one line.
          'gijk' => 0
        }

        hash = {
          'abcdefg' => 0,
          'abcdef'       => 0,
          ^^^^^^^^^^^^^^^^^^^ Align the keys of a hash literal if they span more than one line.
          'gijk' => 0
        }
      RUBY

      expect_correction(<<~RUBY)
        hash = {
          'abcdefg' => 0,
          'abcdef' => 0,
          'gijk' => 0
        }

        hash = {
          'abcdefg' => 0,
          'abcdef' => 0,
          'gijk' => 0
        }
      RUBY
    end

    describe 'table and key config' do
      let(:cop_config) do
        {
          'EnforcedHashRocketStyle' => %w[table key],
          'EnforcedColonStyle' => %w[table key]
        }
      end

      it 'registers an offense and corrects misaligned hash values, ' \
         'prefer table because it is specified first' do
        expect_offense(<<~RUBY)
          hash = {
            'abcdefg' => 0,
            'abcdef'  => 0,
            'gijk'    => 0,
            'a'       => 0,
            'b' => 1,
            ^^^^^^^^ Align the keys and values of a hash literal if they span more than one line.
                  'c' => 1
                  ^^^^^^^^ Align the keys and values of a hash literal if they span more than one line.
          }
        RUBY

        expect_correction(<<~RUBY)
          hash = {
            'abcdefg' => 0,
            'abcdef'  => 0,
            'gijk'    => 0,
            'a'       => 0,
            'b'       => 1,
            'c'       => 1
          }
        RUBY
      end

      it 'corrects a hash with mixed separators into table alignment' do
        expect_offense(<<~RUBY)
          other = {
            foo:  1,
            ^^^^^^^ Align the keys and values of a hash literal if they span more than one line.
            'bar' => 2,
          }
        RUBY

        expect_correction(<<~RUBY)
          other = {
            foo:     1,
            'bar' => 2,
          }
        RUBY
      end

      it 'does not delete a double splat before a pair on the same line' do
        expect_offense(<<~RUBY)
          x = { **a, b:  1,
                **c, dd: 2 }
                ^^^ Align keyword splats with the rest of the hash if it spans more than one line.
        RUBY

        expect_correction(<<~RUBY)
          x = { **a, b:  1,
                     **c, dd: 2 }
        RUBY
      end

      it 'does not delete a double splat before a hash rocket pair on the same line' do
        expect_offense(<<~RUBY)
          x = { **a, :b  => 1,
                **c, :dd => 2 }
                ^^^ Align keyword splats with the rest of the hash if it spans more than one line.
        RUBY

        expect_correction(<<~RUBY)
          x = { **a, :b  => 1,
                     **c, :dd => 2 }
        RUBY
      end

      it 'does not delete a pair before another pair on the same line' do
        expect_no_offenses(<<~RUBY)
          h = {
            a:      1,
            bbbbbb: 2,
            e:      5, f: 6
          }
        RUBY
      end

      it 'registers an offense and corrects a misaligned pair before another pair on the same line' do
        expect_offense(<<~RUBY)
          h = {
            a:   1,
            bb:  2,
            ccc: 3,
            e: 5, f: 6
            ^^^^ Align the keys and values of a hash literal if they span more than one line.
          }
        RUBY

        expect_correction(<<~RUBY)
          h = {
            a:   1,
            bb:  2,
            ccc: 3,
            e:   5, f: 6
          }
        RUBY
      end
    end
  end

  context 'with different settings for => and :' do
    let(:cop_config) do
      {
        'EnforcedHashRocketStyle' => 'key',
        'EnforcedColonStyle' => 'separator'
      }
    end

    it 'registers offenses and correct misaligned entries' do
      expect_offense(<<~RUBY)
        hash1 = {
          a:   0,
          bbb: 1
          ^^^^^^ Align the separators of a hash literal if they span more than one line.
        }
        hash2 = {
            'a' => 0,
          'bbb' => 1
          ^^^^^^^^^^ Align the keys of a hash literal if they span more than one line.
        }
      RUBY

      expect_correction(<<~RUBY)
        hash1 = {
          a:   0,
        bbb: 1
        }
        hash2 = {
            'a' => 0,
            'bbb' => 1
        }
      RUBY
    end

    it 'accepts aligned entries' do
      expect_no_offenses(<<~RUBY)
        hash1 = {
            a: 0,
          bbb: 1
        }
        hash2 = {
          'a' => 0,
          'bbb' => 1
        }
      RUBY
    end
  end

  it 'registers no offense for superclass call without args' do
    expect_no_offenses('super')
  end

  it 'registers no offense for yield without args' do
    expect_no_offenses('yield')
  end

  context 'with `EnforcedColonStyle`: `table`' do
    let(:cop_config) do
      {
        'EnforcedColonStyle' => 'table'
      }
    end

    context 'and misaligned keys' do
      it 'registers an offense and corrects' do
        expect_offense(<<~RUBY)
          foo ab: 1,
              c: 2
              ^^^^ Align the keys and values of a hash literal if they span more than one line.
        RUBY

        expect_correction(<<~RUBY)
          foo ab: 1,
              c:  2
        RUBY
      end
    end

    context 'when using hash value omission', :ruby31 do
      context 'and aligned keys' do
        it 'does not register an offense' do
          expect_no_offenses(<<~RUBY)
            foo ab: 1,
                c:
          RUBY
        end
      end
    end

    context 'when using anonymous keyword rest arguments', :ruby32 do
      context 'and forwarded keyword rest argument after a hash key' do
        it 'registers an offense on the misaligned key and corrects' do
          expect_offense(<<~RUBY)
            def foo(**)
              bar ab: 1,
                  c: 2, **
                  ^^^^ Align the keys and values of a hash literal if they span more than one line.
            end
          RUBY

          expect_correction(<<~RUBY)
            def foo(**)
              bar ab: 1,
                  c:  2, **
            end
          RUBY
        end
      end

      context 'and aligned keys but forwarded keyword rest argument after' do
        it 'does not register an offense on the `forwarded_kwrestarg`' do
          expect_no_offenses(<<~RUBY)
            def foo(**)
              bar a: 1,
                  b: 2, **
            end
          RUBY
        end
      end

      context 'and a misaligned forwarded keyword rest argument' do
        it 'registers an offense and corrects' do
          expect_offense(<<~RUBY)
            def foo(**)
              bar a: 1,
                    **
                    ^^ Align keyword splats with the rest of the hash if it spans more than one line.
            end
          RUBY

          expect_correction(<<~RUBY)
            def foo(**)
              bar a: 1,
                  **
            end
          RUBY
        end
      end
    end

    context 'when the only item is a kwsplat' do
      it 'does not register an offense' do
        expect_no_offenses(<<~RUBY)
          foo({**rest})
        RUBY
      end
    end

    context 'and a double splat argument after a hash key' do
      it 'registers an offense on the misaligned key and corrects' do
        expect_offense(<<~RUBY)
          foo ab: 1,
              c: 2, **rest
              ^^^^ Align the keys and values of a hash literal if they span more than one line.
        RUBY

        expect_correction(<<~RUBY)
          foo ab: 1,
              c:  2, **rest
        RUBY
      end
    end

    context 'and aligned keys but a double splat argument after' do
      it 'does not register an offense on the `kwsplat`' do
        expect_no_offenses(<<~RUBY)
          foo a: 1,
              b: 2, **rest
        RUBY
      end
    end

    context 'and a misaligned double splat argument' do
      it 'registers an offense and corrects' do
        expect_offense(<<~RUBY)
          foo a: 1,
                **rest
                ^^^^^^ Align keyword splats with the rest of the hash if it spans more than one line.
        RUBY

        expect_correction(<<~RUBY)
          foo a: 1,
              **rest
        RUBY
      end
    end

    context 'and a pair after a double splat on the same line' do
      it 'does not register an offense' do
        expect_no_offenses(<<~RUBY)
          x = { **a, b: 1,
                **c, dd: 2 }
        RUBY
      end
    end
  end

  context 'with `EnforcedHashRocketStyle`: `table`' do
    let(:cop_config) do
      {
        'EnforcedHashRocketStyle' => 'table'
      }
    end

    context 'and misaligned keys' do
      it 'registers an offense and corrects' do
        expect_offense(<<~RUBY)
          foo :ab => 1,
              :c => 2
              ^^^^^^^ Align the keys and values of a hash literal if they span more than one line.
        RUBY

        expect_correction(<<~RUBY)
          foo :ab => 1,
              :c  => 2
        RUBY
      end
    end

    context 'when the only item is a kwsplat' do
      it 'does not register an offense' do
        expect_no_offenses(<<~RUBY)
          foo({**rest})
        RUBY
      end
    end

    context 'and a double splat argument after a hash key' do
      it 'registers an offense on the misaligned key and corrects' do
        expect_offense(<<~RUBY)
          foo :ab => 1,
              :c => 2, **rest
              ^^^^^^^ Align the keys and values of a hash literal if they span more than one line.
        RUBY

        expect_correction(<<~RUBY)
          foo :ab => 1,
              :c  => 2, **rest
        RUBY
      end
    end

    context 'and aligned keys but a double splat argument after' do
      it 'does not register an offense on the `kwsplat`' do
        expect_no_offenses(<<~RUBY)
          foo :a => 1,
              :b => 2, **rest
        RUBY
      end
    end

    context 'and a misaligned double splat argument' do
      it 'registers an offense and corrects' do
        expect_offense(<<~RUBY)
          foo :a => 1,
                **rest
                ^^^^^^ Align keyword splats with the rest of the hash if it spans more than one line.
        RUBY

        expect_correction(<<~RUBY)
          foo :a => 1,
              **rest
        RUBY
      end
    end
  end
end
