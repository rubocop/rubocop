# frozen_string_literal: true

desc 'Run the benchmarks in benchmark/, or only those whose file name matches the pattern'
task :benchmark, [:pattern] do |_task, args|
  pattern = Regexp.new(args[:pattern].to_s)
  files = Dir['benchmark/*.rb'].reject { |file| file.end_with?('helper.rb') }.sort
  files = files.select { |file| pattern.match?(File.basename(file, '.rb')) }
  abort "No benchmark in benchmark/ matches #{pattern.inspect}." if files.empty?

  files.each do |file|
    puts "== #{file}"
    sh RbConfig.ruby, file
  end
end
