desc "単体テスト (network 不要)"
task :test do
  ruby "-e", "ARGV.each { |file| require File.expand_path(file) }", *Dir["lib/pico/*_test.rb"].sort
end

desc "実際に PicoRuby を取得して build する通しテスト (PICO_E2E=full で pico build と pico run まで)"
task "test:e2e" do
  ENV["PICO_E2E"] ||= "1"
  ruby "test/e2e_test.rb"
end

desc "gem を作って入れる"
task :install do
  mkdir_p "pkg"
  sh "gem", "build", "picoruby-selfhost.gemspec", "--output", "pkg/picoruby-selfhost.gem"
  sh "gem", "install", "--local", "pkg/picoruby-selfhost.gem"
end

task default: :test
