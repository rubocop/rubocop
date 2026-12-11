# frozen_string_literal: true

RSpec.describe RuboCop::ChangedLines, :isolated_environment do
  subject(:changed_lines) { described_class.new(revision) }

  include FileHelper

  def git(*args)
    _stdout, stderr, status = Open3.capture3('git', *args)

    raise "git #{args.join(' ')} failed: #{stderr}" unless status.success?
  end

  def commit_all(message)
    git('add', '-A')
    git('-c', 'user.email=test@example.com', '-c', 'user.name=Test', 'commit', '-m', message)
  end

  def write(source)
    create_file('lib/example.rb', source)
    source
  end

  let(:revision) { 'HEAD' }
  let(:path) { File.expand_path('lib/example.rb') }

  before do
    git('init')
    git('config', 'maintenance.auto', 'false')
    git('config', 'gc.auto', '0')
    write("one\ntwo\nthree\n")
    commit_all('init')
  end

  it 'is empty for a file that is as the revision has it' do
    expect(changed_lines.in(path, "one\ntwo\nthree\n")).to be_empty
  end

  it 'has the lines that were added or modified' do
    expect(changed_lines.in(path, write("one\n2\nthree\nfour\n"))).to eq(Set[2, 4])
  end

  it 'does not count the lines around a deletion' do
    expect(changed_lines.in(path, write("one\nthree\n"))).to be_empty
  end

  it 'has every line of a new file that git tracks' do
    create_file('lib/added.rb', "one\ntwo\n")
    git('add', '-A')

    expect(changed_lines.in(File.expand_path('lib/added.rb'), "one\ntwo\n")).to eq(Set[1, 2])
  end

  it 'is nil for a file that git does not track' do
    create_file('lib/added.rb', "one\n")

    expect(changed_lines.in(File.expand_path('lib/added.rb'), "one\n")).to be_nil
  end

  it 'is nil in a repository without commits' do
    FileUtils.rm_rf('.git')
    git('init')

    expect(changed_lines.in(path, "one\n")).to be_nil
  end

  it 'finds scattered changes in a large file' do
    lines = (1..2000).map { |number| "line #{number}\n" }
    write(lines.join)
    commit_all('large')
    changed = (4..2000).step(4).to_a
    changed.each { |number| lines[number - 1] = "changed #{number}\n" }

    expect(changed_lines.in(path, write(lines.join))).to eq(changed.to_set)
  end

  context 'when the revision is a range' do
    let(:revision) { 'HEAD~1..HEAD' }

    it 'has the lines the range changed' do
      write("one\ntwo\nthree\nfour\n")
      commit_all('second')

      expect(changed_lines.in(path, "one\ntwo\nthree\nfour\n")).to eq(Set[4])
    end
  end

  context 'when the source of the file is rewritten in memory' do
    before { changed_lines.in(path, write("one\n2\nthree\n")) }

    it 'follows a changed line that moved' do
      expect(changed_lines.in(path, "zero\none\n2\nthree\n")).to eq(Set[3])
    end

    it 'follows a changed line that was rewritten' do
      expect(changed_lines.in(path, "one\ntwo!\nthree\n")).to eq(Set[2])
    end

    it 'does not take a rewritten line for a changed one' do
      expect(changed_lines.in(path, "ONE\n2\nTHREE\n")).to eq(Set[2])
    end

    it 'follows it through one rewrite after another' do
      changed_lines.in(path, "zero\none\n2\nthree\n")

      expect(changed_lines.in(path, "zero\none\ntwo!\nthree\n")).to eq(Set[3])
    end

    it 'asks git again about another file' do
      create_file('lib/other.rb', "one\n")

      expect(changed_lines.in(File.expand_path('lib/other.rb'), "one\n")).to be_nil
    end
  end
end
