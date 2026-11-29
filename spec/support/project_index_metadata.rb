# frozen_string_literal: true

# Helpers for examples tagged with `:project_index`, on top of the shared
# context of that name: the tmpdir/Runner plumbing that exercises the full
# project-index flow against a fixture project.
module ProjectIndexSpecHelpers
  DEFAULT_ALL_COPS = {
    'NewCops' => 'disable',
    # tmpdirs on macOS live under `/var/folders/...` which traverses the
    # `/var` -> `/private/var` symlink. ResultCache otherwise warns on every
    # save. The test isn't exercising symlink protection.
    'AllowSymlinksInCacheRootDirectory' => true
  }.freeze

  def write_rubocop_config(tmpdir, config)
    merged = config.dup
    merged['AllCops'] = DEFAULT_ALL_COPS.merge(merged.fetch('AllCops', {}))
    File.write(File.join(tmpdir, '.rubocop.yml'), YAML.dump(merged))
  end

  def project_index_offenses(tmpdir, cache_root: nil, paths: nil)
    output_path = File.join(tmpdir, 'offenses.json')
    Dir.chdir(tmpdir) do
      config_store = RuboCop::ConfigStore.new
      config_store.options_config = File.join(tmpdir, '.rubocop.yml')
      options = project_index_runner_options(output_path, cache_root)
      RuboCop::Runner.new(options, config_store).run(paths || [tmpdir])
    end
    JSON.load_file(output_path).fetch('files').flat_map do |file|
      file['offenses'].map { |offense| offense.merge('path' => file['path']) }
    end
  end

  private

  def project_index_runner_options(output_path, cache_root)
    options = { formatters: [['json', output_path]] }
    options[:cache] = cache_root ? 'true' : 'false'
    options[:cache_root] = cache_root if cache_root
    options
  end
end

RSpec.configure do |config|
  config.include ProjectIndexSpecHelpers, :project_index
end
