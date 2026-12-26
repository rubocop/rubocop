# frozen_string_literal: true

RSpec.describe RuboCop::Cop::Layout::SpaceBeforeSemicolon, :config do
  let(:config) do
    RuboCop::Config.new(
      'Layout/SpaceInsideBlockBraces' => brace_config,
      'Layout/SpaceInsideParens' => parens_config,
      'Layout/SpaceInsideStringInterpolation' => interpolation_config
    )
  end
  let(:brace_config) { {} }
  let(:parens_config) { {} }
  let(:interpolation_config) { {} }

  it 'registers an offense and corrects space before semicolon' do
    expect_offense(<<~RUBY)
      x = 1 ; y = 2
           ^ Space found before semicolon.
    RUBY

    expect_correction(<<~RUBY)
      x = 1; y = 2
    RUBY
  end

  it 'does not register an offense for no space before semicolons' do
    expect_no_offenses('x = 1; y = 2')
  end

  it 'registers an offense and corrects more than one space before a semicolon' do
    expect_offense(<<~RUBY)
      x = 1  ; y = 2
           ^^ Space found before semicolon.
    RUBY

    expect_correction(<<~RUBY)
      x = 1; y = 2
    RUBY
  end

  context 'inside block braces' do
    shared_examples 'common behavior' do
      it 'accepts no space between an opening brace and a semicolon' do
        expect_no_offenses('test {; }')
      end
    end

    context 'when EnforcedStyle for SpaceInsideBlockBraces is space' do
      let(:brace_config) { { 'Enabled' => true, 'EnforcedStyle' => 'space' } }

      it_behaves_like 'common behavior'

      it 'accepts a space between an opening brace and a semicolon' do
        expect_no_offenses('test { ; }')
      end

      it 'accepts a space between an opening lambda brace and a semicolon' do
        expect_no_offenses('-> { ; }')
      end
    end

    context 'when EnforcedStyle for SpaceInsideBlockBraces is no_space' do
      let(:brace_config) { { 'Enabled' => true, 'EnforcedStyle' => 'no_space' } }

      it_behaves_like 'common behavior'

      it 'registers an offense and corrects a space between an opening brace and a semicolon' do
        expect_offense(<<~RUBY)
          test { ; }
                ^ Space found before semicolon.
        RUBY

        expect_correction(<<~RUBY)
          test {; }
        RUBY
      end
    end
  end

  context 'inside parentheses' do
    context 'when EnforcedStyle for SpaceInsideParens is space' do
      let(:parens_config) { { 'Enabled' => true, 'EnforcedStyle' => 'space' } }

      it 'accepts a space between an opening parenthesis and a semicolon' do
        expect_no_offenses('( ; )')
      end
    end

    context 'when EnforcedStyle for SpaceInsideParens is compact' do
      let(:parens_config) { { 'Enabled' => true, 'EnforcedStyle' => 'compact' } }

      it 'accepts a space between an opening parenthesis and a semicolon' do
        expect_no_offenses('( ; )')
      end
    end

    context 'when EnforcedStyle for SpaceInsideParens is no_space' do
      let(:parens_config) { { 'Enabled' => true, 'EnforcedStyle' => 'no_space' } }

      it 'registers an offense and corrects a space between an opening parenthesis and a semicolon' do
        expect_offense(<<~RUBY)
          ( ; )
           ^ Space found before semicolon.
        RUBY

        expect_correction(<<~RUBY)
          (; )
        RUBY
      end
    end

    context 'when SpaceInsideParens is disabled' do
      let(:parens_config) { { 'Enabled' => false, 'EnforcedStyle' => 'space' } }

      it 'registers an offense and corrects a space between an opening parenthesis and a semicolon' do
        expect_offense(<<~RUBY)
          ( ; )
           ^ Space found before semicolon.
        RUBY

        expect_correction(<<~RUBY)
          (; )
        RUBY
      end
    end
  end

  context 'inside string interpolation' do
    context 'when SpaceInsideStringInterpolation requires a space' do
      let(:interpolation_config) { { 'Enabled' => true, 'EnforcedStyle' => 'space' } }

      it 'accepts a space before a leading semicolon' do
        expect_no_offenses('"#{ ; foo }"')
      end
    end

    context 'when SpaceInsideStringInterpolation is disabled' do
      let(:interpolation_config) { { 'Enabled' => false, 'EnforcedStyle' => 'space' } }

      it 'removes the space before a leading semicolon' do
        expect_offense(<<~'RUBY')
          "#{ ; foo }"
             ^ Space found before semicolon.
        RUBY

        expect_correction(<<~'RUBY')
          "#{; foo }"
        RUBY
      end
    end
  end

  context 'heredocs' do
    it 'registers an offense and corrects' do
      expect_offense(<<~RUBY)
        <<~STR ; x = 1
              ^ Space found before semicolon.
          text
        STR
      RUBY

      expect_correction(<<~RUBY)
        <<~STR; x = 1
          text
        STR
      RUBY
    end
  end
end
