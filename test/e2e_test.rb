require "minitest/autorun"
require "open3"
require "tmpdir"

# 実際に PicoRuby を取得して build する。PICO_E2E=1 で pico test まで、full で pico build と pico run まで
class E2ETest < Minitest::Test
  PICO = File.expand_path("../exe/pico", __dir__)

  def test_new_project_on_the_host
    skip "PICO_E2E=1 で回す" unless ENV["PICO_E2E"]

    dir = Dir.mktmpdir
    @dir = dir
    pico(0, "new", "blink_led")
    @dir = File.join(dir, "blink_led")
    lock = File.read(File.join(@dir, "pico.lock"))

    assert_includes pico(0, "test"), "Total: success: 1, failure: 0"
    assert_includes pico(0, "test", "blink", "-j", "1"), "Total: success: 1, failure: 0"
    pico(1, "test", "nosuch")

    app = File.join(@dir, "mrblib", "blink_led.rb")
    source = File.read(app)
    File.write(app, source.sub("hello", "bye"))
    assert_includes pico(1, "test"), "failure: 1"
    File.write(app, source)

    pico(0, "lock")
    assert_equal lock, File.read(File.join(@dir, "pico.lock"))
    assert_includes pico(0, "rake", "-T"), "picorake test"

    vendored = File.join(@dir, ".pico", "picoruby", "README.md")
    File.write(vendored, "mine", mode: "a")
    assert_includes pico(1, "test"), "README.md"
    system("git", "-C", File.dirname(vendored), "checkout", "--quiet", "--", "README.md", exception: true)

    config = File.join(@dir, "build_config", "host.rb")
    original = File.read(config)
    File.write(config, original.lines.reject { |line| line.include?("picorake-bin") }.join)
    assert_includes pico(1, "test"), "picorake: https://github.com/minishibakobo/picorake.git"
    File.write(config, original)

    return unless ENV["PICO_E2E"] == "full"

    pico(0, "build")
    assert_includes pico(0, "run", "main.rb"), "hello from blink_led"
  ensure
    FileUtils.rm_rf(dir) if dir
  end

  private

  def pico(status, *args)
    started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    out, result = Open3.capture2e(RbConfig.ruby, PICO, *args, chdir: @dir)
    puts format("%6.1fs  exit %d  pico %s", Process.clock_gettime(Process::CLOCK_MONOTONIC) - started, result.exitstatus, args.join(" "))
    assert_equal status, result.exitstatus, out
    out
  end
end
