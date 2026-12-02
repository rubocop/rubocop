# frozen_string_literal: true

RSpec.describe RuboCop::Cop::Lint::LiteralInInterpolation, :config do
  it 'accepts empty interpolation' do
    expect_no_offenses('"this is #{a} silly"')
  end

  it 'accepts interpolation of xstr' do
    expect_no_offenses('"this is #{`a`} silly"')
  end

  it 'accepts interpolation of irange where endpoints are not literals' do
    expect_no_offenses('"this is an irange: #{var1..var2}"')
  end

  it 'accepts interpolation of erange where endpoints are not literals' do
    expect_no_offenses('"this is an erange: #{var1...var2}"')
  end

  shared_examples 'literal interpolation' do |literal, expected = literal|
    it "registers an offense for #{literal} in interpolation " \
       'and removes interpolation around it' do
      expect_offense(<<~'RUBY', literal: literal)
        "this is the #{%{literal}}"
                       ^{literal} Literal interpolation detected.
      RUBY

      expect_correction(<<~RUBY)
        "this is the #{expected}"
      RUBY
    end

    it "removes interpolation around #{literal} when there is more text" do
      expect_offense(<<~'RUBY', literal: literal)
        "this is the #{%{literal}} literally"
                       ^{literal} Literal interpolation detected.
      RUBY

      expect_correction(<<~RUBY)
        "this is the #{expected} literally"
      RUBY
    end

    it "removes interpolation around multiple #{literal}" do
      expect_offense(<<~'RUBY', literal: literal)
        "some #{%{literal}} with #{%{literal}} too"
                ^{literal} Literal interpolation detected.
                _{literal}         ^{literal} Literal interpolation detected.
      RUBY

      expect_correction(<<~RUBY)
        "some #{expected} with #{expected} too"
      RUBY
    end

    context 'when there is non-literal and literal interpolation' do
      context 'when literal interpolation is before non-literal' do
        it 'only removes interpolation around literal' do
          expect_offense(<<~'RUBY', literal: literal)
            "this is #{%{literal}} with #{a} now"
                       ^{literal} Literal interpolation detected.
          RUBY

          expect_correction(<<~RUBY)
            "this is #{expected} with \#{a} now"
          RUBY
        end
      end

      context 'when literal interpolation is after non-literal' do
        it 'only removes interpolation around literal' do
          expect_offense(<<~'RUBY', literal: literal)
            "this is #{a} with #{%{literal}} now"
                                 ^{literal} Literal interpolation detected.
          RUBY

          expect_correction(<<~RUBY)
            "this is \#{a} with #{expected} now"
          RUBY
        end
      end
    end

    it "registers an offense only for final #{literal} in interpolation" do
      expect_offense(<<~'RUBY', literal: literal)
        "this is the #{%{literal};%{literal}}"
                       _{literal} ^{literal} Literal interpolation detected.
      RUBY
    end
  end

  describe 'type int' do
    it_behaves_like('literal interpolation', 1)
    it_behaves_like('literal interpolation', -1)
    it_behaves_like('literal interpolation', '1_123', '1123')
    it_behaves_like('literal interpolation', '123_456_789_123_456_789', '123456789123456789')
    it_behaves_like('literal interpolation', '0xaabb', '43707')
    it_behaves_like('literal interpolation', '0o377', '255')
  end

  describe 'type float' do
    it_behaves_like('literal interpolation', '1.2e-3', '0.0012')
    it_behaves_like('literal interpolation', 2.0)
  end

  describe 'type rational' do
    it_behaves_like('literal interpolation', '1r', '1/1')
    it_behaves_like('literal interpolation', '1.5r', '3/2')
    it_behaves_like('literal interpolation', '[1r]', '[(1/1)]')
  end

  describe 'type complex' do
    it_behaves_like('literal interpolation', '2i', '0+2i')
    it_behaves_like('literal interpolation', '[2i]', '[(0+2i)]')
  end

  describe 'type str' do
    it_behaves_like('literal interpolation', '"double_quot_string"', 'double_quot_string')
    it_behaves_like('literal interpolation', "'single_quot_string'", 'single_quot_string')
    it_behaves_like('literal interpolation', '"double_quot_string: \'"', "double_quot_string: '")
    it_behaves_like('literal interpolation', "'single_quot_string: \"'", 'single_quot_string: \"')
  end

  describe 'type sym' do
    it_behaves_like('literal interpolation', ':symbol', 'symbol')
    it_behaves_like('literal interpolation', ':"symbol"', 'symbol')
    it_behaves_like('literal interpolation',
                    ':"single quot in symbol: \'"', "single quot in symbol: '")
    it_behaves_like('literal interpolation',
                    ":'double quot in symbol: \"'", 'double quot in symbol: \"')

    it 'registers an offense and keeps an escaped double quote of a symbol' do
      expect_offense(<<~'RUBY')
        "#{:"a\"b"}"
           ^^^^^^^ Literal interpolation detected.
      RUBY

      expect_correction(<<~'RUBY')
        "a\"b"
      RUBY
    end

    it 'registers an offense and escapes the backslash of a single-quoted symbol' do
      expect_offense(<<~'RUBY')
        "#{:'a\b'}"
           ^^^^^^ Literal interpolation detected.
      RUBY

      expect_correction(<<~'RUBY')
        "a\\b"
      RUBY
    end

    it 'registers an offense and escapes the backslash of a `%s` symbol' do
      expect_offense(<<~'RUBY')
        "#{%s(a\b)}"
           ^^^^^^^ Literal interpolation detected.
      RUBY

      expect_correction(<<~'RUBY')
        "a\\b"
      RUBY
    end

    it 'registers an offense and escapes `#{` in a single-quoted symbol' do
      expect_offense(<<~'RUBY')
        "#{:'a#{b'}"
           ^^^^^^^ Literal interpolation detected.
      RUBY

      expect_correction(<<~'RUBY')
        "a\#{b"
      RUBY
    end

    it 'registers an offense and escapes `#@` in a single-quoted symbol' do
      expect_offense(<<~'RUBY')
        "#{:'a#@b'}"
           ^^^^^^^ Literal interpolation detected.
      RUBY

      expect_correction(<<~'RUBY')
        "a\#@b"
      RUBY
    end
  end

  describe 'type array' do
    it_behaves_like('literal interpolation', '[]', '[]')
    it_behaves_like('literal interpolation', '["a", "b"]', '[\"a\", \"b\"]')
    it_behaves_like('literal interpolation', "['a', 'b']", '[\"a\", \"b\"]')
    it_behaves_like('literal interpolation', '[1,2]', '[1, 2]')
    it_behaves_like('literal interpolation', '[ 0x10, :a ]', '[16, :a]')
    it_behaves_like('literal interpolation', '%w[]', '[]')
    it_behaves_like('literal interpolation', '%w[v1]', '[\"v1\"]')
    it_behaves_like('literal interpolation', '%w[v1 v2]', '[\"v1\", \"v2\"]')
    it_behaves_like('literal interpolation', '%i[s1 s2]', '[:s1, :s2]')
    it_behaves_like('literal interpolation', '%I[s1 s2]', '[:s1, :s2]')
    it_behaves_like('literal interpolation', '%i[s1     s2]', '[:s1, :s2]')
    it_behaves_like('literal interpolation', '%i[ s1   s2 ]', '[:s1, :s2]')
    it_behaves_like('literal interpolation', '%w["v1"]', '[\"\\\\\"v1\\\\\"\"]')
    it_behaves_like('literal interpolation', '%w[#{v1}]', '[\"\\\\\#{v1}\"]')
    it_behaves_like('literal interpolation', '%w[d\\ e]', '[\"d e\"]')
    it_behaves_like('literal interpolation', '["\\""]', '[\"\\\\\"\"]')
    it_behaves_like('literal interpolation', '["\\#{v1}"]', '[\"\\\\\#{v1}\"]')

    it 'registers an offense and keeps the escaped backslash for a percent array' do
      expect_offense(<<~'RUBY')
        "#{%w[a\\b]}"
           ^^^^^^^^ Literal interpolation detected.
      RUBY

      expect_correction(<<~'RUBY')
        "[\"a\\\\b\"]"
      RUBY
    end

    it 'registers an offense and keeps the escaped backslash for an array' do
      expect_offense(<<~'RUBY')
        "#{["a\\b"]}"
           ^^^^^^^^ Literal interpolation detected.
      RUBY

      expect_correction(<<~'RUBY')
        "[\"a\\\\b\"]"
      RUBY
    end
  end

  describe 'type hash' do
    it_behaves_like('literal interpolation', '{"a" => "b"}', '{\"a\"=>\"b\"}')
    it_behaves_like('literal interpolation', "{ foo: 'bar', :fiz => \"buzz\" }",
                    '{:foo=>\"bar\", :fiz=>\"buzz\"}')
    it_behaves_like('literal interpolation', "{ foo: { fiz: 'buzz' } }", '{:foo=>{:fiz=>\"buzz\"}}')
    it_behaves_like(
      'literal interpolation',
      '{ num: { separate: 1_123, long_separate: 123_456_789_123_456_789, exponent: 1.2e-3 } }',
      '{:num=>{:separate=>1123, :long_separate=>123456789123456789, :exponent=>0.0012}}'
    )
    it_behaves_like('literal interpolation', '{ n_adic_num: { hex: 0xaabb, oct: 0o377 } }',
                    '{:n_adic_num=>{:hex=>43707, :oct=>255}}')
    it_behaves_like(
      'literal interpolation',
      '{ double_quot: { simple: "double_quot", single_in_double: "double_quot: \'" } }',
      '{:double_quot=>{:simple=>\"double_quot\", :single_in_double=>\"double_quot: \'\"}}'
    )
    it_behaves_like(
      'literal interpolation',
      "{ single_quot: { simple: 'single_quot', double_in_single: 'single_quot: \"' } }",
      '{:single_quot=>{:simple=>\"single_quot\", :double_in_single=>\"single_quot: \\\\\\"\"}}'
    )
    it_behaves_like('literal interpolation', '{ bool: { key: true } }', '{:bool=>{:key=>true}}')
    it_behaves_like('literal interpolation', '{ bool: { key: false } }', '{:bool=>{:key=>false}}')
    it_behaves_like('literal interpolation', '{ nil: { key: nil } }', '{:nil=>{:key=>nil}}')
    it_behaves_like('literal interpolation', '{ symbol: { key: :symbol } }',
                    '{:symbol=>{:key=>:symbol}}')
    it_behaves_like('literal interpolation', '{ symbol: { key: :"symbol" } }',
                    '{:symbol=>{:key=>:symbol}}')
    it_behaves_like('literal interpolation', "{ :'foo-bar' => 1 }", '{:\"foo-bar\"=>1}')
    it_behaves_like('literal interpolation', '{ symbol: { key: :"foo-bar" } }',
                    '{:symbol=>{:key=>:\"foo-bar\"}}')
    it_behaves_like('literal interpolation',
                    '{ single_quot_symbol: { key: :"single_quot_in_symbol: \'" } }',
                    '{:single_quot_symbol=>{:key=>:\"single_quot_in_symbol: \'\"}}')
    it_behaves_like('literal interpolation',
                    "{ double_quot_symbol: { key: :'double_quot_in_symbol: \"' } }",
                    '{:double_quot_symbol=>{:key=>:\"double_quot_in_symbol: \\\\\"\"}}')
    it_behaves_like('literal interpolation',
                    '{ single_quot_symbol_not_in_space: { key: :"single_quot_in_symbol:\'" } }',
                    '{:single_quot_symbol_not_in_space=>{:key=>:\"single_quot_in_symbol:\'\"}}')
    it_behaves_like('literal interpolation',
                    '{ single_quot_symbol_in_space: { key: :"single_quot_in_symbol: " } }',
                    '{:single_quot_symbol_in_space=>{:key=>:\"single_quot_in_symbol: \"}}')
    it_behaves_like('literal interpolation', '{ range: { key: 1..2 } }', '{:range=>{:key=>1..2}}')
    it_behaves_like('literal interpolation', '{ range: { key: 1...2 } }', '{:range=>{:key=>1...2}}')
    it_behaves_like('literal interpolation', '{ array: { key: %w[] } }', '{:array=>{:key=>[]}}')
    it_behaves_like('literal interpolation', '{ array: { key: %w[v1] } }',
                    '{:array=>{:key=>[\"v1\"]}}')
    it_behaves_like('literal interpolation', '{ array: { key: %w[v1 v2] } }',
                    '{:array=>{:key=>[\"v1\", \"v2\"]}}')
    it_behaves_like('literal interpolation', '{ array: { key: %i[s1 s2] } }',
                    '{:array=>{:key=>[:s1, :s2]}}')
    it_behaves_like('literal interpolation', '{ array: { key: %I[s1 s2] } }',
                    '{:array=>{:key=>[:s1, :s2]}}')
    it_behaves_like('literal interpolation', '{ array: { key: %i[s1     s2] } }',
                    '{:array=>{:key=>[:s1, :s2]}}')
    it_behaves_like('literal interpolation', '{ array: { key: %i[ s1   s2 ] } }',
                    '{:array=>{:key=>[:s1, :s2]}}')

    # String content of nested hash values must be escaped the same way as
    # top-level interpolated strings, otherwise escaped `#{}`/`#@`/backslashes
    # become live in the resulting literal and change the output.
    it 'keeps escaped interpolation in a hash string value escaped' do
      expect_offense(<<~'RUBY')
        x = "#{ { foo: "\#{bar}" } }"
                ^^^^^^^^^^^^^^^^^^ Literal interpolation detected.
      RUBY

      expect_correction(<<~'RUBY')
        x = "{:foo=>\"\\\#{bar}\"}"
      RUBY
    end

    it 'keeps escaped interpolation in a hash string key escaped' do
      expect_offense(<<~'RUBY')
        x = "#{ { "\#{bar}" => 1 } }"
                ^^^^^^^^^^^^^^^^^^ Literal interpolation detected.
      RUBY

      expect_correction(<<~'RUBY')
        x = "{\"\\\#{bar}\"=>1}"
      RUBY
    end

    it 'keeps backslashes in a hash string value intact' do
      expect_offense(<<~'RUBY')
        x = "#{ { foo: "\\bar" } }"
                ^^^^^^^^^^^^^^^^ Literal interpolation detected.
      RUBY

      expect_correction(<<~'RUBY')
        x = "{:foo=>\"\\\\bar\"}"
      RUBY
    end

    it 'keeps escaped instance variable interpolation in a hash string value escaped' do
      expect_offense(<<~'RUBY')
        x = "#{ { foo: "\#@bar" } }"
                ^^^^^^^^^^^^^^^^^ Literal interpolation detected.
      RUBY

      expect_correction(<<~'RUBY')
        x = "{:foo=>\"\\\#@bar\"}"
      RUBY
    end
  end

  describe 'type else' do
    it_behaves_like('literal interpolation', 'nil', '')
    it_behaves_like('literal interpolation', 1..2)
    it_behaves_like('literal interpolation', 1...2)
    it_behaves_like('literal interpolation', '..2')
    it_behaves_like('literal interpolation', '1..')
    it_behaves_like('literal interpolation', '1 .. 2', '1..2')
    it_behaves_like('literal interpolation', '0x10...1_000', '16...1000')
    it_behaves_like('literal interpolation', "'a'..'b'", 'a..b')
    it_behaves_like('literal interpolation', ':a..:b', 'a..b')
    it_behaves_like('literal interpolation', "['a'..'b', :a..:b]", '[\"a\"..\"b\", :a..:b]')
    it_behaves_like('literal interpolation', '1.5...')
    it_behaves_like('literal interpolation', true)
    it_behaves_like('literal interpolation', false)

    it 'does not register an offense for a beginless range with a string boundary' do
      expect_no_offenses(<<~'RUBY')
        "#{..'a'}"
      RUBY
    end

    it 'does not register an offense for an endless range with a symbol boundary' do
      expect_no_offenses(<<~'RUBY')
        "#{:a..}"
      RUBY
    end

    it 'does not register an offense for an endless range with a `nil` boundary' do
      expect_no_offenses(<<~'RUBY')
        "#{nil..}"
      RUBY
    end

    it 'does not register an offense for an endless range with a rational boundary' do
      expect_no_offenses(<<~'RUBY')
        "#{1r..}"
      RUBY
    end
  end

  shared_examples 'literal interpolation in words literal' do |prefix|
    let(:word) { 'interpolation' }

    it "accepts interpolation of a string literal with space in #{prefix}[]" do
      expect_no_offenses(<<~RUBY)
        #{prefix}[\#{"this interpolation"} is significant]
      RUBY
    end

    it "accepts interpolation of an empty string literal in #{prefix}[]" do
      expect_no_offenses(<<~RUBY)
        #{prefix}[\#{""} is significant]
      RUBY
    end

    it "accepts interpolation of a symbol literal with space in #{prefix}[]" do
      expect_no_offenses(<<~RUBY)
        #{prefix}[\#{:"this interpolation"} is significant]
      RUBY
    end

    it "accepts interpolation of an array literal containing a string with space in #{prefix}[]" do
      expect_no_offenses(<<~RUBY)
        #{prefix}[\#{["this interpolation"]} is significant]
      RUBY
    end

    it "accepts interpolation of an array literal containing a symbol with space in #{prefix}[]" do
      expect_no_offenses(<<~RUBY)
        #{prefix}[\#{[:"this interpolation"]} is significant]
      RUBY
    end

    it "removes interpolation of a string literal without space in #{prefix}[]" do
      expect_offense(<<~'RUBY', prefix: prefix, literal: word.inspect)
        %{prefix}[this #{%{literal}} is not significant]
        _{prefix}        ^{literal} Literal interpolation detected.
      RUBY

      expect_correction(<<~RUBY)
        #{prefix}[this #{word} is not significant]
      RUBY
    end

    it "removes interpolation of a symbol literal without space in #{prefix}[]" do
      expect_offense(<<~'RUBY', prefix: prefix, literal: word.to_sym.inspect)
        %{prefix}[this #{%{literal}} is not significant]
        _{prefix}        ^{literal} Literal interpolation detected.
      RUBY

      expect_correction(<<~RUBY)
        #{prefix}[this #{word} is not significant]
      RUBY
    end

    it "removes interpolation of an array containing a string literal without space in #{prefix}[]" do
      expect_offense(<<~'RUBY', prefix: prefix, literal: [word].inspect)
        %{prefix}[this #{%{literal}} is not significant]
        _{prefix}        ^{literal} Literal interpolation detected.
      RUBY

      expect_correction(<<~RUBY)
        #{prefix}[this #{[word].inspect.gsub('"', '\"')} is not significant]
      RUBY
    end

    it "removes interpolation of an array containing a symbol literal without space in #{prefix}[]" do
      expect_offense(<<~'RUBY', prefix: prefix, literal: [word.to_sym].inspect)
        %{prefix}[this #{%{literal}} is not significant]
        _{prefix}        ^{literal} Literal interpolation detected.
      RUBY

      expect_correction(<<~RUBY)
        #{prefix}[this #{[word.to_sym].inspect} is not significant]
      RUBY
    end
  end

  it_behaves_like('literal interpolation in words literal', '%W')
  it_behaves_like('literal interpolation in words literal', '%I')

  it 'handles nested interpolations when autocorrecting' do
    expect_offense(<<~'RUBY')
      "this is #{"#{1}"} silly"
                    ^ Literal interpolation detected.
    RUBY
    # next iteration fixes this
    expect_correction(<<~'RUBY', loop: false)
      "this is #{"1"} silly"
    RUBY
  end

  shared_examples 'special keywords' do |keyword|
    it "accepts strings like #{keyword}" do
      expect_no_offenses(<<~RUBY)
        %("this is \#{#{keyword}} silly")
      RUBY
    end

    it "registers an offense and autocorrects interpolation after #{keyword}" do
      expect_offense(<<~'RUBY', keyword: keyword)
        "this is the #{%{keyword}} #{1}"
                       _{keyword}    ^ Literal interpolation detected.
      RUBY

      expect_correction(<<~RUBY)
        "this is the \#{#{keyword}} 1"
      RUBY
    end
  end

  it_behaves_like('special keywords', '__FILE__')
  it_behaves_like('special keywords', '__LINE__')
  it_behaves_like('special keywords', '__END__')
  it_behaves_like('special keywords', '__ENCODING__')

  shared_examples 'non-special string literal interpolation' do |string|
    it "registers an offense for #{string} and removes the interpolation " \
       "and quotes around #{string}" do
      expect_offense(<<~'RUBY', string: string)
        "this is the #{%{string}}"
                       ^{string} Literal interpolation detected.
      RUBY

      expect_correction(<<~RUBY)
        "this is the #{string.gsub(/'|"/, '')}"
      RUBY
    end
  end

  it_behaves_like('non-special string literal interpolation', %('foo'))
  it_behaves_like('non-special string literal interpolation', %("foo"))

  it 'handles double quotes in single quotes when autocorrecting' do
    expect_offense(<<~'RUBY')
      "this is #{'"'} silly"
                 ^^^ Literal interpolation detected.
    RUBY

    expect_correction(<<~'RUBY')
      "this is \" silly"
    RUBY
  end

  it 'handles double quotes in double quotes when autocorrecting' do
    expect_offense(<<~'RUBY')
      "this is #{"\""} silly"
                 ^^^^ Literal interpolation detected.
    RUBY

    expect_correction(<<~'RUBY')
      "this is \" silly"
    RUBY
  end

  it 'handles escaped interpolation text in double quotes when autocorrecting' do
    expect_offense(<<~'RUBY')
      "this is #{"\#{1}"} silly"
                 ^^^^^^^ Literal interpolation detected.
    RUBY

    expect_correction(<<~'RUBY')
      "this is \#{1} silly"
    RUBY
  end

  it 'escapes a trailing `#` that the following `{` would turn into an interpolation' do
    expect_offense(<<~'RUBY')
      /^(#{'#'}{1,6})\s/
           ^^^ Literal interpolation detected.
    RUBY

    expect_correction(<<~'RUBY')
      /^(\#{1,6})\s/
    RUBY
  end

  it 'escapes a trailing `#` that the following `@` would turn into an interpolation in a string' do
    expect_offense(<<~'RUBY')
      "#{'#'}@foo"
         ^^^ Literal interpolation detected.
    RUBY

    expect_correction(<<~'RUBY')
      "\#@foo"
    RUBY
  end

  it 'does not register an offense when a preceding `#` would turn the value into an interpolation' do
    expect_no_offenses(<<~'RUBY')
      "##{'{'}foo}"
    RUBY
  end

  it 'does not register an offense when removing an empty string would join a preceding `#` and a following `{`' do
    expect_no_offenses(<<~'RUBY')
      "##{''}{foo}"
    RUBY
  end

  it 'does not register an offense when removing `nil` would join a preceding `#` and a following `@`' do
    expect_no_offenses(<<~'RUBY')
      "##{nil}@foo"
    RUBY
  end

  it 'does not register an offense when removing `nil` would join a preceding `#` and a following `{` in a regexp' do
    expect_no_offenses(<<~'RUBY')
      /##{nil}{2}/
    RUBY
  end

  it 'registers an offense when removing an empty string leaves an escaped `#` before a `{`' do
    expect_offense(<<~'RUBY')
      "\##{''}{foo}"
           ^^ Literal interpolation detected.
    RUBY

    expect_correction(<<~'RUBY')
      "\#{foo}"
    RUBY
  end

  it 'does not join a `#` and a `{` from two adjacent interpolations' do
    expect_offense(<<~'RUBY')
      "#{'#'}#{'{'}foo}"
         ^^^ Literal interpolation detected.
               ^^^ Literal interpolation detected.
    RUBY

    expect_correction(<<~'RUBY')
      "##{'{'}foo}"
    RUBY
  end

  it 'does not join a `#` and a `{` across an adjacent empty interpolation' do
    expect_offense(<<~'RUBY')
      "#{'#'}#{''}{foo}"
         ^^^ Literal interpolation detected.
               ^^ Literal interpolation detected.
    RUBY

    expect_correction(<<~'RUBY')
      "##{''}{foo}"
    RUBY
  end

  it 'registers an offense and corrects two adjacent interpolations' do
    expect_offense(<<~'RUBY')
      "#{1}#{2}"
         ^ Literal interpolation detected.
             ^ Literal interpolation detected.
    RUBY

    expect_correction(<<~RUBY, loop: false)
      "12"
    RUBY
  end

  it 'handles backslash in single quotes when autocorrecting' do
    expect_offense(<<~'RUBY')
      x = "ABC".gsub(/(A)(B)(C)/, "D#{'\2'}F")
                                      ^^^^ Literal interpolation detected.
      "this is #{'\n'} silly"
                 ^^^^ Literal interpolation detected.
      "this is #{%q(\n)} silly"
                 ^^^^^^ Literal interpolation detected.
    RUBY

    expect_correction(<<~'RUBY')
      x = "ABC".gsub(/(A)(B)(C)/, "D\\2F")
      "this is \\n silly"
      "this is \\n silly"
    RUBY
  end

  it 'handles backslash in double quotes when autocorrecting' do
    expect_offense(<<~'RUBY')
      "this is #{"\n"} silly"
                 ^^^^ Literal interpolation detected.
      "this is #{%(\n)} silly"
                 ^^^^^ Literal interpolation detected.
      "this is #{%Q(\n)} silly"
                 ^^^^^^ Literal interpolation detected.
    RUBY

    expect_correction(<<~RUBY)
      "this is#{trailing_whitespace}
       silly"
      "this is#{trailing_whitespace}
       silly"
      "this is#{trailing_whitespace}
       silly"
    RUBY
  end

  it 'does not register an offense when space literal at the end of heredoc line' do
    expect_no_offenses(<<~RUBY)
      <<~HERE
        Line with explicit space literal at the end. \#{'  '}
      HERE
    RUBY
  end

  it 'does not register an offense when space literal with spaces inside the interpolation is at the end of heredoc line' do
    expect_no_offenses(<<~RUBY)
      <<~HERE
        Line with explicit space literal at the end. \#{ ' ' }
      HERE
    RUBY
  end

  it 'does not register an offense when an ideographic space literal is at the end of heredoc line' do
    expect_no_offenses(<<~RUBY)
      <<~HERE
        Line with explicit ideographic space literal at the end. \#{'\u3000'}
      HERE
    RUBY
  end

  it 'does not register an offense for an array literal with a heredoc' do
    expect_no_offenses(<<~'RUBY')
      "#{[<<~TEXT, 1]}"
        text
      TEXT
    RUBY
  end

  it 'does not register an offense for a hash literal with a heredoc' do
    expect_no_offenses(<<~'RUBY')
      "#{{ foo: <<~TEXT }}"
        text
      TEXT
    RUBY
  end

  context 'in string-like contexts' do
    let(:literal) { '42' }
    let(:expected) { '42' }

    it 'removes interpolation in symbols' do
      expect_offense(<<~'RUBY', literal: literal)
        :"this is the #{%{literal}}"
                        ^{literal} Literal interpolation detected.
      RUBY

      expect_correction(<<~RUBY)
        :"this is the #{expected}"
      RUBY
    end

    it 'removes interpolation in backticks' do
      expect_offense(<<~'RUBY', literal: literal)
        `this is the #{%{literal}}`
                       ^{literal} Literal interpolation detected.
      RUBY

      expect_correction(<<~RUBY)
        `this is the #{expected}`
      RUBY
    end

    it 'removes interpolation in regular expressions' do
      expect_offense(<<~'RUBY', literal: literal)
        /this is the #{%{literal}}/
                       ^{literal} Literal interpolation detected.
      RUBY

      expect_correction(<<~RUBY)
        /this is the #{expected}/
      RUBY
    end
  end

  context 'handling regexp special characters' do
    context 'when inside a `regexp` literal' do
      it 'properly escapes a forward slash' do
        expect_offense(<<~'RUBY')
          /test#{'/'}test/
                 ^^^ Literal interpolation detected.
        RUBY

        expect_correction(<<~'RUBY')
          /test\/test/
        RUBY
      end

      it 'properly escapes multiple forward slashes' do
        expect_offense(<<~'RUBY')
          /test#{'/a/b/c/'}test/
                 ^^^^^^^^^ Literal interpolation detected.
        RUBY

        expect_correction(<<~'RUBY')
          /test\/a\/b\/c\/test/
        RUBY
      end

      it 'handles escaped forward slashes' do
        expect_offense(<<~'RUBY')
          /test#{'\\/'}test/
                 ^^^^^ Literal interpolation detected.
        RUBY

        expect_correction(<<~'RUBY')
          /test\/test/
        RUBY
      end

      it 'handles escaped backslashes' do
        expect_offense(<<~'RUBY')
          /test#{'\\\\/'}test/
                 ^^^^^^^ Literal interpolation detected.
        RUBY

        expect_correction(<<~'RUBY')
          /test\\\/test/
        RUBY
      end
    end

    context 'when the literal has a backslash' do
      it 'keeps a regexp escape of a string as it is' do
        expect_offense(<<~'RUBY')
          /a#{'b\d'}c/
              ^^^^^ Literal interpolation detected.
        RUBY

        expect_correction(<<~'RUBY')
          /ab\dc/
        RUBY
      end

      it 'keeps a regexp escape of a double-quoted string as it is' do
        expect_offense(<<~'RUBY')
          /a#{"b\\d"}c/
              ^^^^^^ Literal interpolation detected.
        RUBY

        expect_correction(<<~'RUBY')
          /ab\dc/
        RUBY
      end

      it 'keeps a regexp escape of a symbol as it is' do
        expect_offense(<<~'RUBY')
          %r{a#{:'b\d'}c}
                ^^^^^^ Literal interpolation detected.
        RUBY

        expect_correction(<<~'RUBY')
          %r{ab\dc}
        RUBY
      end

      it 'keeps an escaped backslash as it is' do
        expect_offense(<<~'RUBY')
          /a#{'\\\\'}b/
              ^^^^^^ Literal interpolation detected.
        RUBY

        expect_correction(<<~'RUBY')
          /a\\b/
        RUBY
      end

      it 'does not escape a double quote' do
        expect_offense(<<~'RUBY')
          /a#{'b"c'}d/
              ^^^^^ Literal interpolation detected.
        RUBY

        expect_correction(<<~RUBY)
          /ab"cd/
        RUBY
      end

      it 'escapes `#{`' do
        expect_offense(<<~'RUBY')
          /a#{'b#{c'}d/
              ^^^^^^ Literal interpolation detected.
        RUBY

        expect_correction(<<~'RUBY')
          /ab\#{cd/
        RUBY
      end
    end

    context 'when inside a %r{} `regexp`' do
      it 'does not escape the autocorrection' do
        expect_offense(<<~'RUBY')
          %r{test#{'/'}test}
                   ^^^ Literal interpolation detected.
        RUBY

        expect_correction(<<~RUBY)
          %r{test/test}
        RUBY
      end
    end

    context 'when inside a non-`regexp` node' do
      it 'does not escape the autocorrection' do
        expect_offense(<<~'RUBY')
          "test#{'/'}test"
                 ^^^ Literal interpolation detected.
        RUBY

        expect_correction(<<~RUBY)
          "test/test"
        RUBY
      end
    end

    context 'with invalid string literal' do
      it 'registers an offense' do
        expect_offense(<<~'RUBY')
          "#{"\201\203"}"
             ^^^^^^^^^^ Literal interpolation detected.
        RUBY

        expect_correction(<<~'RUBY')
          "\201\203"
        RUBY
      end
    end
  end

  it 'does not register an offense for an array inside a regexp' do
    expect_no_offenses(<<~'RUBY')
      /#{%w[a b c]}/
    RUBY
  end

  context 'when the value contains a delimiter of the enclosing literal' do
    it 'does not register an offense for an opening brace inside a %r{} `regexp`' do
      expect_no_offenses(<<~'RUBY')
        %r{foo#{'{'}bar}
      RUBY
    end

    it 'does not register an offense for a closing parenthesis inside a %() string' do
      expect_no_offenses(<<~'RUBY')
        %(foo#{')'}bar)
      RUBY
    end

    it 'does not register an offense for a backtick inside backticks' do
      expect_no_offenses(<<~'RUBY')
        `foo#{'`'}bar`
      RUBY
    end

    it 'does not register an offense for a closing bracket inside a %W[] array' do
      expect_no_offenses(<<~'RUBY')
        %W[foo#{']'}bar]
      RUBY
    end

    it 'does not register an offense for a forward slash inside a %// string' do
      expect_no_offenses(<<~'RUBY')
        %/foo#{'/'}bar/
      RUBY
    end

    it 'registers an offense for a double quote inside a %Q"" string' do
      expect_offense(<<~'RUBY')
        %Q"foo#{'"'}bar"
                ^^^ Literal interpolation detected.
      RUBY

      expect_correction(<<~'RUBY')
        %Q"foo\"bar"
      RUBY
    end
  end
end
