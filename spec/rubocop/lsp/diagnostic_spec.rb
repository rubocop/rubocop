# frozen_string_literal: true

require 'rubocop/lsp/diagnostic'

RSpec.describe RuboCop::LSP::Diagnostic do
  include CopHelper

  subject(:diagnostic) do
    described_class.new(nil, offense, 'file:///path/to/file.rb', nil, processed_source)
  end

  let(:source) do
    <<~RUBY
      # frozen_string_literal: true
      sql = <<~SQL
        SELECT * FROM some_table_with_long_name_that_is_over_limit
      SQL
    RUBY
  end

  let(:processed_source) do
    RuboCop::ProcessedSource.new(source, ruby_version, 'file.rb', parser_engine: parser_engine)
  end
  let(:location) { processed_source.buffer.line_range(3) }
  let(:offense) do
    RuboCop::Cop::Offense.new(:warning, location, 'Line is too long.', 'Layout/LineLength')
  end

  it 'inserts block disable comments for multiline string literals' do
    edits = diagnostic.send(:line_disable_comment).map do |edit|
      range = edit.range
      {
        range: {
          start: range.start.to_hash,
          end: range.end.to_hash
        },
        newText: edit.new_text
      }
    end

    expect(edits).to eq(
      [
        {
          range: {
            start: { line: 1, character: 0 },
            end: { line: 1, character: 0 }
          },
          newText: "# rubocop:disable Layout/LineLength\n"
        },
        {
          range: {
            start: { line: 3, character: 3 },
            end: { line: 3, character: 3 }
          },
          newText: "\n# rubocop:enable Layout/LineLength"
        }
      ]
    )
  end

  context 'when the line has a comment' do
    let(:location) { processed_source.buffer.line_range(1) }

    # Positions are counted in UTF-16 code units, which is what clients use by default.
    def edited_source
      edit = diagnostic.send(:line_disable_comment).first
      line = utf16_bytes(source.chomp)
      line.insert(edit.range.start.character * 2, utf16_bytes(edit.new_text))
      line.force_encoding(Encoding::UTF_16LE).encode(Encoding::UTF_8)
    end

    def utf16_bytes(string)
      string.encode(Encoding::UTF_16LE).b
    end

    {
      'foo # bar' =>
        'foo # bar # rubocop:disable Layout/LineLength',
      'foo # rubocop:disable Style/Foo' =>
        'foo # rubocop:disable Style/Foo,Layout/LineLength',
      'foo # rubocop:disable Style/Foo, Style/Bar -- reason' =>
        'foo # rubocop:disable Style/Foo, Style/Bar,Layout/LineLength -- reason',
      'foo("😀") # rubocop:disable Style/Foo -- 😀' =>
        'foo("😀") # rubocop:disable Style/Foo,Layout/LineLength -- 😀',
      'foo # rubocop:todo Style/Foo' =>
        'foo # rubocop:todo Style/Foo,Layout/LineLength',
      'foo #rubocop:disable Style/Foo' =>
        'foo #rubocop:disable Style/Foo,Layout/LineLength',
      'foo # rubocop:disable-next Style/Foo' =>
        'foo # rubocop:disable-next Style/Foo # rubocop:disable Layout/LineLength',
      'foo # rubocop:enable Style/Foo' =>
        'foo # rubocop:enable Style/Foo # rubocop:disable Layout/LineLength',
      'foo # rubocop:disable' =>
        'foo # rubocop:disable # rubocop:disable Layout/LineLength',
      "=begin\nfoo # rubocop:disable Style/Foo\n=end" =>
        "=begin # rubocop:disable Layout/LineLength\nfoo # rubocop:disable Style/Foo\n=end",
      'foo(" # rubocop:disable Style/Foo")' =>
        'foo(" # rubocop:disable Style/Foo") # rubocop:disable Layout/LineLength'
    }.each do |line, expected|
      context "with #{line.inspect}" do
        let(:source) { "#{line}\n" }

        it 'returns the expected edit' do
          expect(edited_source).to eq(expected)
        end
      end
    end
  end
end
