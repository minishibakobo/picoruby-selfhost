require_relative "lib/pico/version"

Gem::Specification.new do |spec|
  spec.name = "picoruby-selfhost"
  spec.version = Pico::VERSION
  spec.summary = "PicoRuby をローカルで使う道具箱の入口 (pico コマンド)"
  spec.authors = ["minishibakobo"]
  spec.homepage = "https://github.com/minishibakobo/picoruby-selfhost"
  spec.license = "MIT"
  spec.required_ruby_version = ">= 4.0"
  spec.files = Dir["exe/*", "lib/**/*.rb", "templates/**/*", "README.md", "LICENSE", base: __dir__]
               .select { |file| File.file?(File.join(__dir__, file)) }
               .reject { |file| file.start_with?("lib/") && file.end_with?("_test.rb") }
  spec.bindir = "exe"
  spec.executables = ["pico"]
end
