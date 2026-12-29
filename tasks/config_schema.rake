# frozen_string_literal: true

desc 'Update the JSON schema of the configuration that the docs publish'
task :update_config_schema do
  # A new process, as a release changes the version after this one has loaded it.
  ruby '-Ilib', '-rrubocop', '-e', 'puts RuboCop::ConfigSchema.new(strict: false).to_json',
       out: 'docs/modules/ROOT/attachments/config_schema.json'
end
