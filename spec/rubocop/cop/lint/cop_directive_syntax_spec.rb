# frozen_string_literal: true

RSpec.describe RuboCop::Cop::Lint::CopDirectiveSyntax, :config do
  describe 'autocorrection' do
    it 'inserts the missing comma between two cop names' do
      expect_offense(<<~RUBY)
        # rubocop:disable Layout/LineLength Style/Encoding
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Malformed directive comment detected. Cop names must be separated by commas. Comment in the directive must start with `--`.
      RUBY

      expect_correction(<<~RUBY)
        # rubocop:disable Layout/LineLength, Style/Encoding
      RUBY
    end

    it 'inserts the missing commas between three cop names' do
      expect_offense(<<~RUBY)
        # rubocop:disable Layout/LineLength Style/Encoding Lint/Void
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Malformed directive comment detected. Cop names must be separated by commas. Comment in the directive must start with `--`.
      RUBY

      expect_correction(<<~RUBY)
        # rubocop:disable Layout/LineLength, Style/Encoding, Lint/Void
      RUBY
    end

    it 'inserts the missing comma when only some commas are present' do
      expect_offense(<<~RUBY)
        # rubocop:disable Layout/LineLength, Style/Encoding Lint/Void
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Malformed directive comment detected. Cop names must be separated by commas. Comment in the directive must start with `--`.
      RUBY

      expect_correction(<<~RUBY)
        # rubocop:disable Layout/LineLength, Style/Encoding, Lint/Void
      RUBY
    end

    it 'replaces a `#` comment marker with `--`' do
      expect_offense(<<~RUBY)
        # rubocop:disable Layout/LineLength # this is why
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Malformed directive comment detected. Cop names must be separated by commas. Comment in the directive must start with `--`.
      RUBY

      expect_correction(<<~RUBY)
        # rubocop:disable Layout/LineLength -- this is why
      RUBY
    end

    it 'keeps punctuation in a `#` comment verbatim' do
      expect_offense(<<~RUBY)
        # rubocop:disable Layout/LineLength # the URL below is long, sadly
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Malformed directive comment detected. Cop names must be separated by commas. Comment in the directive must start with `--`.
      RUBY

      expect_correction(<<~RUBY)
        # rubocop:disable Layout/LineLength -- the URL below is long, sadly
      RUBY
    end

    it 'replaces a `#` comment marker with `--` in a `push` directive' do
      expect_offense(<<~RUBY)
        # rubocop:push +Layout/LineLength # this is why
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Malformed directive comment detected. Cop names must be separated by commas. Comment in the directive must start with `--`.
      RUBY

      expect_correction(<<~RUBY)
        # rubocop:push +Layout/LineLength -- this is why
      RUBY
    end

    it 'replaces a `#` comment marker with `--` in a `next` directive' do
      expect_offense(<<~RUBY)
        # rubocop:next +Layout/LineLength # this is why
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Malformed directive comment detected. Cop names must be separated by commas. Comment in the directive must start with `--`.
      RUBY

      expect_correction(<<~RUBY)
        # rubocop:next +Layout/LineLength -- this is why
      RUBY
    end

    it 'replaces a `#` comment marker with `--` in a `pop` directive' do
      expect_offense(<<~RUBY)
        # rubocop:pop # this is why
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^ Malformed directive comment detected. Cop names must be separated by commas. Comment in the directive must start with `--`.
      RUBY

      expect_correction(<<~RUBY)
        # rubocop:pop -- this is why
      RUBY
    end

    # The directive would still disable nothing, but it would no longer be reported.
    it 'does not replace a `#` comment marker when no cop is named' do
      expect_offense(<<~RUBY)
        # rubocop:disable # reason
        ^^^^^^^^^^^^^^^^^^^^^^^^^^ Malformed directive comment detected. Cop names must be separated by commas. Comment in the directive must start with `--`.
      RUBY

      expect_no_corrections
    end

    it 'does not treat a `#` glued to the following text as a comment marker' do
      expect_offense(<<~RUBY)
        # rubocop:disable Metrics/AbcSize #15578
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Malformed directive comment detected. Cop names must be separated by commas. Comment in the directive must start with `--`.
      RUBY

      expect_no_corrections
    end

    # Correcting these would mean guessing where the cop names end, and a wrong
    # guess would disable a cop the author never named.
    it 'does not correct an unmarked trailing comment' do
      expect_offense(<<~RUBY)
        # rubocop:disable Layout/LineLength this is why
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Malformed directive comment detected. Cop names must be separated by commas. Comment in the directive must start with `--`.
      RUBY

      expect_no_corrections
    end

    it 'does not correct a comment whose first word is a department name' do
      expect_offense(<<~RUBY)
        # rubocop:disable Metrics/AbcSize Metrics are noisy in this file
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Malformed directive comment detected. Cop names must be separated by commas. Comment in the directive must start with `--`.
      RUBY

      expect_no_corrections
    end

    it 'does not correct a comment that mixes a department name into prose' do
      expect_offense(<<~RUBY)
        # rubocop:disable Layout/LineLength Style choice, leave it
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Malformed directive comment detected. Cop names must be separated by commas. Comment in the directive must start with `--`.
      RUBY

      expect_no_corrections
    end

    it 'does not correct cop names followed by a comment' do
      expect_offense(<<~RUBY)
        # rubocop:disable Layout/LineLength Style/Encoding this is why
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Malformed directive comment detected. Cop names must be separated by commas. Comment in the directive must start with `--`.
      RUBY

      expect_no_corrections
    end

    it 'does not correct a department name after a cop name' do
      expect_offense(<<~RUBY)
        # rubocop:disable Style/Eval Security
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Malformed directive comment detected. Cop names must be separated by commas. Comment in the directive must start with `--`.
      RUBY

      expect_no_corrections
    end

    it 'does not correct an unqualified cop name after a cop name' do
      expect_offense(<<~RUBY)
        # rubocop:disable Layout/LineLength Encoding
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Malformed directive comment detected. Cop names must be separated by commas. Comment in the directive must start with `--`.
      RUBY

      expect_no_corrections
    end

    it 'does not correct an ambiguous unqualified cop name after a cop name' do
      expect_offense(<<~RUBY)
        # rubocop:disable Layout/LineLength SelfAssignment
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Malformed directive comment detected. Cop names must be separated by commas. Comment in the directive must start with `--`.
      RUBY

      expect_no_corrections
    end

    it 'does not correct lowercase words that resolve to cop names' do
      expect_offense(<<~RUBY)
        # rubocop:disable Metrics/BlockNesting for loop
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Malformed directive comment detected. Cop names must be separated by commas. Comment in the directive must start with `--`.
      RUBY

      expect_no_corrections
    end

    it 'does not insert commas between `push` arguments' do
      expect_offense(<<~RUBY)
        # rubocop:push +Layout/LineLength Style/Encoding
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Malformed directive comment detected. Cop names must be separated by commas. Comment in the directive must start with `--`.
      RUBY

      expect_no_corrections
    end

    it 'does not insert commas between `next` arguments' do
      expect_offense(<<~RUBY)
        # rubocop:next +Layout/LineLength Style/Encoding
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Malformed directive comment detected. Cop names must be separated by commas. Comment in the directive must start with `--`.
      RUBY

      expect_no_corrections
    end

    it 'does not insert a comma after `all`' do
      expect_offense(<<~RUBY)
        # rubocop:enable all Style/Encoding
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Malformed directive comment detected. Cop names must be separated by commas. Comment in the directive must start with `--`.
      RUBY

      expect_no_corrections
    end

    it 'does not correct a stray trailing comma' do
      expect_offense(<<~RUBY)
        # rubocop:disable Layout/LineLength,
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Malformed directive comment detected. Cop names must be separated by commas. Comment in the directive must start with `--`.
      RUBY

      expect_no_corrections
    end

    it 'does not correct stray trailing punctuation' do
      expect_offense(<<~RUBY)
        # rubocop:disable Layout/LineLength:
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Malformed directive comment detected. Cop names must be separated by commas. Comment in the directive must start with `--`.
      RUBY

      expect_no_corrections
    end

    it 'does not correct a directive with a missing mode name' do
      expect_offense(<<~RUBY)
        # rubocop:
        ^^^^^^^^^^ Malformed directive comment detected. The mode name is missing.
      RUBY

      expect_no_corrections
    end
  end

  it 'does not register an offense for a single cop name' do
    expect_no_offenses(<<~RUBY)
      # rubocop:disable Layout/LineLength
    RUBY
  end

  it 'does not register an offense for a single cop department' do
    expect_no_offenses(<<~RUBY)
      # rubocop:disable Layout
    RUBY
  end

  it 'does not register an offense for multiple cops' do
    expect_no_offenses(<<~RUBY)
      # rubocop:disable Layout/LineLength, Style/Encoding
    RUBY
  end

  it 'does not register an offense for `all` cops' do
    expect_no_offenses(<<~RUBY)
      # rubocop:disable all
    RUBY
  end

  it 'does not register an offense for enable directives' do
    expect_no_offenses(<<~RUBY)
      # rubocop:enable Layout/LineLength
    RUBY
  end

  it 'does not register an offense for todo directives' do
    expect_no_offenses(<<~RUBY)
      # rubocop:todo Layout/LineLength
    RUBY
  end

  it 'registers an offense for multiple cops a without comma' do
    expect_offense(<<~RUBY)
      # rubocop:disable Layout/LineLength Style/Encoding
      ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Malformed directive comment detected. Cop names must be separated by commas. Comment in the directive must start with `--`.
    RUBY
  end

  it 'registers an offense for duplicate directives' do
    expect_offense(<<~RUBY)
      # rubocop:disable Layout/LineLength # rubocop:disable Style/Encoding
      ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Malformed directive comment detected. Only the first directive on a line takes effect. List the cop names in a single directive instead.
    RUBY

    expect_correction(<<~RUBY)
      # rubocop:disable Layout/LineLength, Style/Encoding
    RUBY
  end

  it 'registers an offense for missing cop name' do
    expect_offense(<<~RUBY)
      # rubocop:disable
      ^^^^^^^^^^^^^^^^^ Malformed directive comment detected. The cop name is missing.
    RUBY
  end

  it 'registers an offense for incorrect mode' do
    expect_offense(<<~RUBY)
      # rubocop:disabled Layout/LineLength
      ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Malformed directive comment detected. The mode name must be one of `enable`, `disable`, `disable-next`, `enable-next`, `todo`, `todo-next`, `next`, `push`, or `pop`.
    RUBY
  end

  it 'registers an offense if the mode name is missing' do
    expect_offense(<<~RUBY)
      # rubocop:
      ^^^^^^^^^^ Malformed directive comment detected. The mode name is missing.
    RUBY
  end

  it 'does not register an offense when a comment does not start with `# rubocop:`, which is not a directive comment' do
    expect_no_offenses(<<~RUBY)
      # "rubocop:disable Layout/LineLength"
    RUBY
  end

  it 'does not register an offense for duplicate comment out' do
    expect_no_offenses(<<~RUBY)
      # # rubocop:disable Layout/LineLength
    RUBY
  end

  it 'does not register an offense for an extra trailing comment' do
    expect_no_offenses(<<~RUBY)
      # rubocop:disable Layout/LineLength -- This is a good comment.
    RUBY
  end

  it 'does not register an offense when a trailing comment mentions another directive' do
    expect_no_offenses(<<~RUBY)
      # rubocop:disable Layout/LineLength -- see # rubocop:disable Style/Encoding in old branch
    RUBY
  end

  it 'does not register an offense for a single line directive with trailing comment' do
    expect_no_offenses(<<~RUBY)
      a = 1 # rubocop:disable Layout/LineLength -- This is a good comment.
    RUBY
  end

  it 'does not register an offense for a single line directive whose trailing comment mentions another directive' do
    expect_no_offenses(<<~RUBY)
      a = 1 # rubocop:disable Layout/LineLength -- see # rubocop:disable Style/Encoding in old branch
    RUBY
  end

  it 'registers an offense when trailing comment does not start with `--`' do
    expect_offense(<<~RUBY)
      # rubocop:disable Layout/LineLength == This is a bad comment.
      ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Malformed directive comment detected. Cop names must be separated by commas. Comment in the directive must start with `--`.
    RUBY
  end

  context 'with `-next` directives' do
    it 'does not register an offense for a `disable-next` on its own line' do
      expect_no_offenses(<<~RUBY)
        # rubocop:disable-next Layout/LineLength
        foo
      RUBY
    end

    it 'does not register an offense for a `todo-next` with a trailing comment' do
      expect_no_offenses(<<~RUBY)
        # rubocop:todo-next Layout/LineLength -- reason
        foo
      RUBY
    end

    it 'registers an offense for a `disable-next` at the end of a code line' do
      expect_offense(<<~RUBY)
        foo # rubocop:disable-next Layout/LineLength
            ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ A `-next` directive must be on its own line, above the statement it applies to.
        bar
      RUBY
    end

    it 'registers an offense for an unknown cop name in a `disable-next`' do
      expect_offense(<<~RUBY)
        # rubocop:disable-next Layout/LineLenght
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Unknown cop name `Layout/LineLenght` (did you mean `Layout/LineLength`?).
        foo
      RUBY
    end
  end

  context 'with `next` directives' do
    it 'does not register an offense for signed arguments on their own line' do
      expect_no_offenses(<<~RUBY)
        # rubocop:next +Layout/LineLength -Style/For -- tradeoff
        foo
      RUBY
    end

    it 'registers an offense for unsigned arguments' do
      expect_offense(<<~RUBY)
        # rubocop:next Layout/LineLength
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Malformed directive comment detected. `push` and `next` arguments must be `+`- or `-`-prefixed cop names, and `pop` takes no arguments.
        foo
      RUBY
    end

    it 'registers an offense for a bare `next`' do
      expect_offense(<<~RUBY)
        # rubocop:next
        ^^^^^^^^^^^^^^ Malformed directive comment detected. The cop name is missing.
        foo
      RUBY
    end

    it 'registers an offense for a `next` at the end of a code line' do
      expect_offense(<<~RUBY)
        foo # rubocop:next -Layout/LineLength
            ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ A `-next` directive must be on its own line, above the statement it applies to.
        bar
      RUBY
    end

    it 'registers an offense for an unknown cop name in a signed argument' do
      expect_offense(<<~RUBY)
        # rubocop:next -Layout/LineLenght
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Unknown cop name `Layout/LineLenght` (did you mean `Layout/LineLength`?).
        foo
      RUBY
    end
  end

  context 'with `enable-next` directives' do
    it 'does not register an offense for an `enable-next` on its own line' do
      expect_no_offenses(<<~RUBY)
        # rubocop:disable Layout/LineLength
        # rubocop:enable-next Layout/LineLength
        foo
        # rubocop:enable Layout/LineLength
      RUBY
    end

    it 'registers an offense for an `enable-next` at the end of a code line' do
      expect_offense(<<~RUBY)
        foo # rubocop:enable-next Layout/LineLength
            ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ A `-next` directive must be on its own line, above the statement it applies to.
        bar
      RUBY
    end

    it 'registers an offense for a bare `enable-next`' do
      expect_offense(<<~RUBY)
        # rubocop:enable-next
        ^^^^^^^^^^^^^^^^^^^^^ Malformed directive comment detected. The cop name is missing.
        foo
      RUBY
    end

    it 'registers an offense for an unknown cop name' do
      expect_offense(<<~RUBY)
        # rubocop:enable-next Layout/LineLenght
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Unknown cop name `Layout/LineLenght` (did you mean `Layout/LineLength`?).
        foo
      RUBY
    end
  end

  context 'with `push` and `pop` argument validation' do
    it 'registers an offense for unsigned `push` arguments' do
      expect_offense(<<~RUBY)
        # rubocop:push Layout/LineLength
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Malformed directive comment detected. `push` and `next` arguments must be `+`- or `-`-prefixed cop names, and `pop` takes no arguments.
      RUBY
    end

    it 'registers an offense for an unknown cop name in a `push` argument' do
      expect_offense(<<~RUBY)
        # rubocop:push -Layout/LineLenght
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Unknown cop name `Layout/LineLenght` (did you mean `Layout/LineLength`?).
      RUBY
    end

    it 'registers an offense for `pop` with arguments' do
      expect_offense(<<~RUBY)
        # rubocop:pop +Layout/LineLength
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Malformed directive comment detected. `push` and `next` arguments must be `+`- or `-`-prefixed cop names, and `pop` takes no arguments.
      RUBY
    end

    it 'does not register an offense for a bare `push` and `pop`' do
      expect_no_offenses(<<~RUBY)
        # rubocop:push
        # rubocop:pop
      RUBY
    end
  end

  context 'with a near-miss directive keyword' do
    it 'registers an offense for a typo in the keyword' do
      expect_offense(<<~RUBY)
        # rucocop:disable Layout/LineLength
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Malformed directive comment detected. The directive keyword must be `rubocop`, not `rucocop`.
      RUBY
    end

    it 'registers an offense for a wrongly-cased keyword' do
      expect_offense(<<~RUBY)
        # RuboCop:disable Layout/LineLength
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Malformed directive comment detected. The directive keyword must be `rubocop`, not `RuboCop`.
      RUBY
    end

    it 'registers an offense for a trailing near-miss directive' do
      expect_offense(<<~RUBY)
        a = 1 # robocop:disable Layout/LineLength
              ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Malformed directive comment detected. The directive keyword must be `rubocop`, not `robocop`.
      RUBY
    end

    it 'does not register an offense for other tools directives' do
      expect_no_offenses(<<~RUBY)
        # pylint: disable=foo
      RUBY
    end

    it 'does not register an offense for prose mentioning a mode name after a colon' do
      expect_no_offenses(<<~RUBY)
        # TODO: disable the cop here eventually
      RUBY
    end
  end

  context 'with an unknown cop name' do
    it 'registers an offense with a suggestion for a misspelled cop name' do
      expect_offense(<<~RUBY)
        # rubocop:disable Layout/LineLenght
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Unknown cop name `Layout/LineLenght` (did you mean `Layout/LineLength`?).
      RUBY
    end

    it 'registers an offense in a list of cop names' do
      expect_offense(<<~RUBY)
        # rubocop:disable Layout/LineLength, Style/Encodingg
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Unknown cop name `Style/Encodingg` (did you mean `Style/Encoding`?).
      RUBY
    end

    it 'registers an offense for an unknown cop name in an enable directive' do
      expect_offense(<<~RUBY)
        # rubocop:enable Layout/LineLenght
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Unknown cop name `Layout/LineLenght` (did you mean `Layout/LineLength`?).
      RUBY
    end

    it 'does not register an offense for an unqualified cop name that resolves' do
      expect_no_offenses(<<~RUBY)
        # rubocop:disable LineLength
      RUBY
    end
  end

  context 'with the old name of a cop renamed with a warning', :isolated_environment, :mock_obsoletion do
    include FileHelper

    before do
      create_file(obsoletion_configuration_path, <<~YAML)
        renamed:
          Style/OldFor:
            new_name: Style/For
            severity: warning
      YAML
    end

    it 'does not register an offense' do
      expect_no_offenses(<<~RUBY)
        # rubocop:disable Style/OldFor
      RUBY
    end
  end

  context 'with more than one directive on a line' do
    let(:msg) do
      'Malformed directive comment detected. Only the first directive on a line takes effect. ' \
        'List the cop names in a single directive instead.'
    end

    it 'registers an offense and combines two disable directives' do
      expect_offense(<<~RUBY, msg: msg)
        x = 1 # rubocop:disable Style/For # rubocop:disable Metrics/AbcSize
              ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ %{msg}
      RUBY

      expect_correction(<<~RUBY)
        x = 1 # rubocop:disable Style/For, Metrics/AbcSize
      RUBY
    end

    it 'combines two `-next` directives without mangling the mode name' do
      expect_offense(<<~RUBY, msg: msg)
        # rubocop:disable-next Style/For # rubocop:disable-next Metrics/AbcSize
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ %{msg}
        x = 1
      RUBY

      expect_correction(<<~RUBY)
        # rubocop:disable-next Style/For, Metrics/AbcSize
        x = 1
      RUBY
    end

    it 'combines a `todo` and a `disable` under the first mode' do
      expect_offense(<<~RUBY, msg: msg)
        x = 1 # rubocop:todo Style/For # rubocop:disable Metrics/AbcSize
              ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ %{msg}
      RUBY

      expect_correction(<<~RUBY)
        x = 1 # rubocop:todo Style/For, Metrics/AbcSize
      RUBY
    end

    it 'does not correct directives of different modes' do
      expect_offense(<<~RUBY, msg: msg)
        x = 1 # rubocop:disable Style/For # rubocop:enable Metrics/AbcSize
              ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ %{msg}
      RUBY

      expect_no_corrections
    end

    it 'does not correct when a reason separates the directives' do
      expect_offense(<<~RUBY, msg: msg)
        x = 1 # rubocop:disable Style/For -- keep it # rubocop:disable Metrics/AbcSize
              ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ %{msg}
      RUBY

      expect_no_corrections
    end

    it 'does not correct when one of the directives disables all cops' do
      expect_offense(<<~RUBY, msg: msg)
        x = 1 # rubocop:disable Style/For # rubocop:disable all
              ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ %{msg}
      RUBY

      expect_no_corrections
    end

    it 'does not register an offense for a single directive listing several cops' do
      expect_no_offenses(<<~RUBY)
        x = 1 # rubocop:disable Style/For, Metrics/AbcSize
      RUBY
    end
  end
end
