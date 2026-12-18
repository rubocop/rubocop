# frozen_string_literal: true

$LOAD_PATH.unshift(File.expand_path('../lib', __dir__))
require 'benchmark/ips'
require 'fileutils'
require 'rubocop'
require 'stringio'
require 'tmpdir'

# Inputs that don't depend on the code under test, so that two checkouts of
# RuboCop get the same work: the fixtures in benchmark/fixtures, and files
# that this builds from them with Ruby's own code.
module BenchmarkHelper
  FIXTURES = File.join(__dir__, 'fixtures')
  PROJECT = File.join(FIXTURES, 'project')
  RUBY_VERSION_TARGET = 3.4

  module_function

  def fixture(name)
    File.read(File.join(FIXTURES, name))
  end

  def typical
    @typical ||= fixture('typical.rb')
  end

  def small
    @small ||= <<~RUBY
      # frozen_string_literal: true

      class Small
        def call(value)
          value.to_s
        end
      end
    RUBY
  end

  # The typical file, repeated in modules of their own, as a big file or a
  # generated one is.
  def large(copies = 30)
    @large ||= {}
    @large[copies] ||= begin
      body = typical.delete_prefix("# frozen_string_literal: true\n\n").sub(/^require .*\n/, '')
      parts = Array.new(copies) { |i| "module Generated#{i}\n#{body.gsub(/^(?=.)/, '  ')}end\n" }
      "# frozen_string_literal: true\n\nrequire 'json'\nrequire 'set'\n\n#{parts.join("\n")}"
    end
  end

  # A large literal, such as a generated table of data.
  def table(rows = 1000)
    @table ||= {}
    @table[rows] ||= begin
      lines = Array.new(rows) { |i| "  { id: #{i}, name: 'row #{i}', tags: %w[a b c] }," }
      "# frozen_string_literal: true\n\nTABLE = [\n#{lines.join("\n")}\n].freeze\n"
    end
  end

  # A parsed file, with the configuration and cops that a runner gives it.
  def processed_source(source, path = 'example.rb')
    path = File.join(PROJECT, path)
    RuboCop::ProcessedSource.new(source, RUBY_VERSION_TARGET, path).tap do |processed|
      processed.config = config
      processed.registry = registry
    end
  end

  def config
    @config ||= RuboCop::ConfigStore.new.for_file(File.join(PROJECT, 'example.rb'))
  end

  def registry
    @registry ||= RuboCop::Cop::Registry.new(RuboCop::Cop::Registry.all)
  end

  def cop_classes(department = nil)
    classes = RuboCop::Cop::Registry.all
    department ? classes.select { |c| c.department == department } : classes
  end

  def team(department = nil, options = {})
    RuboCop::Cop::Team.mobilize(cop_classes(department), config, options)
  end

  # Runs the command line in process, with its output discarded, and returns
  # its exit status.
  def cli(*args, stdin: nil)
    out = StringIO.new
    err = StringIO.new
    previous = [$stdout, $stderr, $stdin]
    $stdout = out
    $stderr = err
    $stdin = StringIO.new(stdin) if stdin
    RuboCop::CLI.new.run(args)
  ensure
    $stdout, $stderr, $stdin = previous
  end

  # A directory that's removed when the benchmarks end.
  def temporary_directory
    @temporary ||= []
    # The real path, as RuboCop refuses a cache root under a symlink (macOS's /var).
    File.realpath(Dir.mktmpdir('rubocop-duel')).tap { |dir| @temporary << dir }
  end

  def remove_temporary_directories
    (@temporary || []).each { |dir| FileUtils.rm_rf(dir) }
  end

  # A temporary project of +count+ files, which the typical file's size
  # and contents make up, and a configuration.
  def project(count)
    dir = temporary_directory
    FileUtils.cp(Dir.glob(File.join(PROJECT, '.rubocop*.yml')), dir)
    count.times do |i|
      sub = File.join(dir, 'app', "group#{i % 10}")
      FileUtils.mkdir_p(sub)
      File.write(File.join(sub, "file#{i}.rb"), typical.gsub('Shop', "Shop#{i}"))
    end
    dir
  end
end

at_exit { BenchmarkHelper.remove_temporary_directories }

# Runs the benchmarks that the block adds, with the same settings for every
# script: a short warm-up and a measurement long enough for a steady rate.
def run_benchmarks(time: 3, warmup: 1)
  puts "Ruby #{RUBY_VERSION}, RuboCop #{RuboCop::Version::STRING}"
  Benchmark.ips do |x|
    x.config(time: time, warmup: warmup)
    yield(x)
  end
end
