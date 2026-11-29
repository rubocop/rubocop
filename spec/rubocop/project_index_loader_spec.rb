# frozen_string_literal: true

RSpec.describe RuboCop::ProjectIndexLoader do
  describe '.supported_rubydex?' do
    it 'accepts the minimum supported version' do
      stub_const('Rubydex::VERSION', described_class::MINIMUM_RUBYDEX_VERSION)

      expect(described_class).to be_supported_rubydex
    end

    it 'accepts a newer version' do
      stub_const('Rubydex::VERSION', '0.10.0')

      expect(described_class).to be_supported_rubydex
    end

    it 'rejects an older version' do
      stub_const('Rubydex::VERSION', '0.3.9')

      expect(described_class).not_to be_supported_rubydex
    end

    it 'rejects a missing gem' do
      hide_const('Rubydex')

      expect(described_class).not_to be_supported_rubydex
    end
  end

  describe '.unavailable_reason' do
    it 'asks for a newer Ruby on an unsupported Ruby' do
      stub_const('RUBY_VERSION', '3.1.6')

      expect(described_class.unavailable_reason)
        .to eq('`rubydex` requires Ruby 3.2 or later (current: 3.1.6).')
    end

    it 'asks to install the gem when it is missing' do
      stub_const('RUBY_VERSION', '3.4.0')
      hide_const('Rubydex')

      expect(described_class.unavailable_reason)
        .to eq("the `rubydex` gem is not installed. Add `gem 'rubydex'` to your Gemfile.")
    end

    it 'asks to update the gem when it is too old' do
      stub_const('RUBY_VERSION', '3.4.0')
      stub_const('Rubydex::VERSION', '0.2.5')
      minimum = described_class::MINIMUM_RUBYDEX_VERSION

      expect(described_class.unavailable_reason)
        .to eq("`rubydex` #{minimum} or later is required (current: 0.2.5). " \
               'Update the `rubydex` gem.')
    end
  end

  describe '.bundled_gem_directories' do
    def gem_spec(path, source)
      instance_double(Gem::Specification, full_gem_path: path, source: source)
    end

    def forget_directories
      return unless described_class.instance_variable_defined?(:@bundled_gem_directories)

      described_class.remove_instance_variable(:@bundled_gem_directories)
    end

    before { forget_directories }
    after { forget_directories }

    it 'returns the directories of the bundled gems, except for those sourced from the project' do
      path = Bundler::Source::Path.allocate
      specs = [gem_spec('/gems/a', Bundler::Source::Rubygems.allocate),
               gem_spec('/gems/b', Bundler::Source::Git.allocate),
               gem_spec('/sibling', path),
               gem_spec('/project/engines/c', path),
               gem_spec('/project', Bundler::Source::Gemspec.allocate)]
      allow(Bundler).to receive_messages(
        root: Pathname('/project'), load: instance_double(Bundler::Runtime, specs: specs)
      )

      expect(described_class.bundled_gem_directories).to eq(['/gems/a', '/gems/b', '/sibling'])
    end

    it 'returns no directories outside a bundle' do
      allow(Bundler::SharedHelpers).to receive(:in_bundle?).and_return(nil)

      expect(described_class.bundled_gem_directories).to be_empty
    end
  end

  describe '.bundled_gem_source_files' do
    it 'returns the Ruby files under each bundled gem lib directory' do
      Dir.mktmpdir do |gem_dir|
        FileUtils.mkdir_p(File.join(gem_dir, 'lib', 'fake'))
        source = File.join(gem_dir, 'lib', 'fake', 'gem_base.rb')
        File.write(source, "class GemBase\nend\n")
        spec = instance_double(Gem::Specification, full_gem_path: gem_dir)
        allow(Bundler).to receive(:load).and_return(instance_double(Bundler::Runtime,
                                                                    specs: [spec]))

        expect(described_class.bundled_gem_source_files).to eq([source])
      end
    end

    it 'returns no files outside a bundle' do
      allow(Bundler::SharedHelpers).to receive(:in_bundle?).and_return(nil)

      expect(described_class.bundled_gem_source_files).to be_empty
    end

    it 'returns no files and warns when the bundle cannot be loaded' do
      allow(Bundler).to receive(:load).and_raise(Bundler::GemfileNotFound)

      files = nil
      expect do
        files = described_class.bundled_gem_source_files
      end.to output(/Indexing the project only/).to_stderr
      expect(files).to be_empty
    end
  end

  describe '.core_signature_paths' do
    def stage_rbs(gem_dir, version)
      %w[core stdlib].map do |name|
        File.join(gem_dir, 'gems', "rbs-#{version}", name).tap { |dir| FileUtils.mkdir_p(dir) }
      end
    end

    before { allow(Gem).to receive(:loaded_specs).and_return({}) }

    it 'prefers the `rbs` gem of the bundle' do
      Dir.mktmpdir do |gem_dir|
        locked = stage_rbs(gem_dir, '3.9.5')
        stage_rbs(gem_dir, '3.10.0')
        spec = instance_double(Gem::Specification,
                               full_gem_path: File.join(gem_dir, 'gems', 'rbs-3.9.5'))
        allow(Gem).to receive_messages(path: [gem_dir], default_dir: gem_dir,
                                       loaded_specs: { 'rbs' => spec })

        expect(described_class.core_signature_paths).to eq(locked)
      end
    end

    it 'returns the signature directories of the newest `rbs` gem' do
      Dir.mktmpdir do |gem_dir|
        stage_rbs(gem_dir, '3.9.5')
        newest = stage_rbs(gem_dir, '3.10.0')
        allow(Gem).to receive_messages(path: [gem_dir], default_dir: gem_dir)

        expect(described_class.core_signature_paths).to eq(newest)
      end
    end

    it 'finds the `rbs` gem that ships with Ruby when the gem path is a bundle' do
      Dir.mktmpdir do |tmpdir|
        bundle_dir = File.join(tmpdir, 'vendor')
        default_dir = File.join(tmpdir, 'ruby')
        bundled = stage_rbs(default_dir, '3.8.0')
        allow(Gem).to receive_messages(path: [bundle_dir], default_dir: default_dir)

        expect(described_class.core_signature_paths).to eq(bundled)
      end
    end

    it 'returns nothing when `rbs` is not installed' do
      Dir.mktmpdir do |gem_dir|
        allow(Gem).to receive_messages(path: [gem_dir], default_dir: gem_dir)

        expect(described_class.core_signature_paths).to be_empty
      end
    end
  end

  describe '.build_index', :project_index do
    def staged_project(source)
      Dir.mktmpdir do |tmpdir|
        path = File.join(tmpdir, 'app.rb')
        File.write(path, source)
        yield tmpdir, path
      end
    end

    it 'indexes the RBS signatures of Ruby core' do
      staged_project("class Report\nend\n") do |_tmpdir, path|
        graph = described_class.build_index([path])

        # Rubydex declares `Class` built-in with an empty body; its members come from
        # the core signatures alone. `Class#new` is what stops a constructor lookup
        # where Ruby stops it, instead of walking on into `Object`'s instance methods.
        expect(graph['Class'].members.map(&:name)).to include('Class#new()')
      end
    end

    it 'indexes the project when the core signatures cannot be located' do
      staged_project("class Report\nend\n") do |_tmpdir, path|
        allow(described_class).to receive(:core_signature_paths).and_return([])

        graph = described_class.build_index([path])

        expect(graph['Report']).not_to be_nil
        expect(graph['Class'].members.to_a).to be_empty
      end
    end

    it 'does not let the core `BasicObject#initialize` signature make an ancestry stateful' do
      # `BasicObject` declares `initialize` in the core signatures, but it is the
      # no-op `super` would reach anyway, so `Lint/MissingSuper` must still treat a
      # root-only ancestry as stateless.
      source = "class Report\n  def initialize\n    @foo = 1\n  end\nend\n"
      staged_project(source) do |tmpdir, _path|
        write_rubocop_config(tmpdir, 'AllCops' => { 'UseProjectIndex' => true })

        offenses = project_index_offenses(tmpdir)

        expect(offenses.select { |offense| offense['cop_name'] == 'Lint/MissingSuper' }).to be_empty
      end
    end
  end

  describe 'AllCops/ProjectIndexIncludesGems', :project_index do
    let(:child_source) do
      <<~RUBY
        class Child < GemBase
          def initialize
            @foo = 1
          end
        end
      RUBY
    end

    def missing_super_offenses(project_dir)
      offenses = project_index_offenses(project_dir)
      offenses.select { |offense| offense['cop_name'] == 'Lint/MissingSuper' }
    end

    def with_fake_gem_project(include_gems:)
      Dir.mktmpdir do |tmpdir|
        stage_fake_gem(tmpdir)

        project_dir = File.join(tmpdir, 'project')
        FileUtils.mkdir_p(project_dir)
        File.write(File.join(project_dir, 'child.rb'), child_source)
        config = {
          'AllCops' => { 'UseProjectIndex' => true, 'ProjectIndexIncludesGems' => include_gems }
        }
        write_rubocop_config(project_dir, config)

        yield project_dir
      end
    end

    def stage_fake_gem(tmpdir)
      gem_source = File.join(tmpdir, 'gem', 'lib', 'gem_base.rb')
      FileUtils.mkdir_p(File.dirname(gem_source))
      File.write(gem_source, "class GemBase\nend\n")
      allow(described_class).to receive(:bundled_gem_source_files).and_return([gem_source])
    end

    it 'resolves ancestry through gem sources when enabled' do
      with_fake_gem_project(include_gems: true) do |project_dir|
        expect(missing_super_offenses(project_dir)).to be_empty
      end
    end

    it 'keeps gem ancestry unresolved when disabled' do
      with_fake_gem_project(include_gems: false) do |project_dir|
        expect(missing_super_offenses(project_dir).size).to eq(1)
      end
    end
  end
end
