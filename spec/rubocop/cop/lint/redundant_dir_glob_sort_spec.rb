# frozen_string_literal: true

RSpec.describe RuboCop::Cop::Lint::RedundantDirGlobSort, :config do
  context 'when Ruby 3.0 or higher', :ruby30 do
    it 'registers an offense and correction when using `Dir.glob.sort`' do
      expect_offense(<<~RUBY)
        Dir.glob(Rails.root.join('test', '*.rb')).sort.each(&method(:require))
                                                  ^^^^ Remove redundant `sort`.
      RUBY

      expect_correction(<<~RUBY)
        Dir.glob(Rails.root.join('test', '*.rb')).each(&method(:require))
      RUBY
    end

    it 'registers an offense and correction when using `::Dir.glob.sort`' do
      expect_offense(<<~RUBY)
        ::Dir.glob(Rails.root.join('test', '*.rb')).sort.each(&method(:require))
                                                    ^^^^ Remove redundant `sort`.
      RUBY

      expect_correction(<<~RUBY)
        ::Dir.glob(Rails.root.join('test', '*.rb')).each(&method(:require))
      RUBY
    end

    it 'registers an offense and correction when using `Dir[].sort.each do`' do
      expect_offense(<<~RUBY)
        Dir['./lib/**/*.rb'].sort.each do |file|
                             ^^^^ Remove redundant `sort`.
        end
      RUBY

      expect_correction(<<~RUBY)
        Dir['./lib/**/*.rb'].each do |file|
        end
      RUBY
    end

    it 'registers an offense and correction when using `sort` with a leading dot on its own line' do
      expect_offense(<<~RUBY)
        Dir
          .glob(pattern)
          .sort
           ^^^^ Remove redundant `sort`.
          .each do |file|
          end
      RUBY

      expect_correction(<<~RUBY)
        Dir
          .glob(pattern)
          .each do |file|
          end
      RUBY
    end

    it 'registers an offense and correction keeping a comment before `sort` with a leading dot' do
      expect_offense(<<~RUBY)
        Dir
          .glob(pattern) # comment
          .sort
           ^^^^ Remove redundant `sort`.
          .each do |file|
          end
      RUBY

      expect_correction(<<~RUBY)
        Dir
          .glob(pattern) # comment
          .each do |file|
          end
      RUBY
    end

    it 'registers an offense and correction keeping a comment before `sort` with a leading dot followed by a method call' do
      expect_offense(<<~RUBY)
        Dir.glob(pattern) # comment
          .sort.each { |file| file }
           ^^^^ Remove redundant `sort`.
      RUBY

      expect_correction(<<~RUBY)
        Dir.glob(pattern) # comment
          .each { |file| file }
      RUBY
    end

    it 'registers an offense and correction keeping a comment after a trailing dot before `sort`' do
      expect_offense(<<~RUBY)
        Dir.glob(pattern). # comment
          sort.
          ^^^^ Remove redundant `sort`.
          each { |file| file }
      RUBY

      expect_correction(<<~RUBY)
        Dir.glob(pattern) # comment
          .
          each { |file| file }
      RUBY
    end

    it 'registers an offense and correction when using `sort` with a trailing dot' do
      expect_offense(<<~RUBY)
        Dir.glob(pattern).
          sort.
          ^^^^ Remove redundant `sort`.
          each do |file|
          end
      RUBY

      expect_correction(<<~RUBY)
        Dir.glob(pattern).
          each do |file|
          end
      RUBY
    end

    it 'registers an offense and correction when using `Dir[].sort.each(&do_something)`' do
      expect_offense(<<~RUBY)
        Dir['./lib/**/*.rb'].sort.each(&method(:require))
                             ^^^^ Remove redundant `sort`.
      RUBY

      expect_correction(<<~RUBY)
        Dir['./lib/**/*.rb'].each(&method(:require))
      RUBY
    end

    it 'does not autocorrect when the glob pattern ends between the dot and `sort`' do
      expect_offense(<<~RUBY)
        Dir.glob(<<~PATTERN).
          *.rb
        PATTERN
          sort[0]
          ^^^^ Remove redundant `sort`.
      RUBY

      expect_no_corrections
    end

    it 'does not autocorrect when a previous argument has a heredoc before the leading dot' do
      expect_offense(<<~RUBY)
        use(<<~OTHER, Dir['*.rb']
          other
        OTHER
          .sort.first)
           ^^^^ Remove redundant `sort`.
      RUBY

      expect_no_corrections
    end

    it 'autocorrects when `sort` precedes the heredoc body' do
      expect_offense(<<~RUBY)
        Dir.glob(<<~PATTERN).sort.first
                             ^^^^ Remove redundant `sort`.
          *.rb
        PATTERN
      RUBY

      expect_correction(<<~RUBY)
        Dir.glob(<<~PATTERN).first
          *.rb
        PATTERN
      RUBY
    end

    it 'does not register an offense when not using `sort` with `sort: false` option for `Dir`' do
      expect_no_offenses(<<~RUBY)
        Dir.glob(Rails.root.join('test', '*.rb'), sort: false).each do
        end
      RUBY
    end

    it "does not register an offense when using `Dir.glob('./b/*.txt', './a/*.txt').sort`" do
      expect_no_offenses(<<~RUBY)
        Dir.glob('./b/*.txt', './a/*.txt').sort.each(&method(:require))
      RUBY
    end

    it 'does not register an offense when using `Dir.glob(*path).sort`' do
      expect_no_offenses(<<~RUBY)
        Dir.glob(*path).sort.each(&method(:require))
      RUBY
    end

    it "does not register an offense when using `Dir['./b/*.txt', './a/*.txt'].sort`" do
      expect_no_offenses(<<~RUBY)
        Dir['./b/*.txt', './a/*.txt'].sort.each(&method(:require))
      RUBY
    end

    it 'does not register an offense when using `Dir[*path].sort`' do
      expect_no_offenses(<<~RUBY)
        Dir[*path].sort.each(&method(:require))
      RUBY
    end

    it 'registers an offense and corrects a standalone `Dir.glob(...).sort`' do
      expect_offense(<<~RUBY)
        Dir.glob('./lib/**/*.rb').sort
                                  ^^^^ Remove redundant `sort`.
      RUBY

      expect_correction(<<~RUBY)
        Dir.glob('./lib/**/*.rb')
      RUBY
    end

    it 'does not register an offense for a receiverless `sort`' do
      expect_no_offenses(<<~RUBY)
        sort { |a, b| a <=> b }
      RUBY
    end

    it 'does not register an offense when `sort` is given a comparator block' do
      expect_no_offenses(<<~RUBY)
        Dir.glob('./lib/**/*.rb').sort { |a, b| b <=> a }.each(&method(:require))
      RUBY
    end

    it 'does not register an offense when `sort` is given a numbered-parameter block' do
      expect_no_offenses(<<~RUBY)
        Dir.glob('./lib/**/*.rb').sort { _2 <=> _1 }.each(&method(:require))
      RUBY
    end

    it 'does not register an offense when `sort` is given a block-pass argument' do
      expect_no_offenses(<<~RUBY)
        Dir.glob('./lib/**/*.rb').sort(&comparator).each(&method(:require))
      RUBY
    end

    it 'does not register an offense when using `collection.sort`' do
      expect_no_offenses(<<~RUBY)
        collection.sort
      RUBY
    end
  end

  context 'when Ruby 2.7 or lower', :ruby27, unsupported_on: :prism do
    it 'does not register an offense when using `Dir.glob.sort`' do
      expect_no_offenses(<<~RUBY)
        Dir.glob(Rails.root.join('test', '*.rb')).sort.each(&method(:require))
      RUBY
    end

    it 'does not register an offense when using `::Dir.glob.sort`' do
      expect_no_offenses(<<~RUBY)
        ::Dir.glob(Rails.root.join('test', '*.rb')).sort.each(&method(:require))
      RUBY
    end

    it 'does not register an offense when using `Dir[].sort.each do`' do
      expect_no_offenses(<<~RUBY)
        Dir['./lib/**/*.rb'].sort.each do |file|
        end
      RUBY
    end

    it 'does not register an offense when using `Dir[].sort.each(&do_something)`' do
      expect_no_offenses(<<~RUBY)
        Dir['./lib/**/*.rb'].sort.each(&method(:require))
      RUBY
    end
  end

  it 'does not register an offense when not using `sort` for `Dir`' do
    expect_no_offenses(<<~RUBY)
      Dir['./lib/**/*.rb'].each do |file|
      end
    RUBY
  end

  it 'does not register an offense when using `sort` without a receiver' do
    expect_no_offenses(<<~RUBY)
      sort.do_something
    RUBY
  end
end
