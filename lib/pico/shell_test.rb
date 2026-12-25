require_relative "../../test/test_helper"
require "open3"

class ShellTest < PicoTestCase
  def shell = Pico::Shell.new

  def test_run_reports_the_status_of_the_command
    capture_io do
      shell.run(RbConfig.ruby, "-e", "exit 0")
      assert_equal 3, assert_raises(Pico::Error) { shell.run(RbConfig.ruby, "-e", "exit 3") }.status
      assert_equal 127, assert_raises(Pico::Error) { shell.run("pico-no-such-command") }.status
      assert_equal 127, assert_raises(Pico::Error) { shell.exec("pico-no-such-command") }.status
    end
  end

  def test_capture_returns_stdout_and_shows_stderr_on_failure
    assert_equal "out", shell.capture(RbConfig.ruby, "-e", "print :out; warn :err")
    assert_match "why", assert_raises(Pico::Error) { shell.capture(RbConfig.ruby, "-e", "abort 'why'") }.message
  end

  # locale の無い環境で、bundle exec 越しに始めた pico の子が UTF-8 で、Bundler の外にいること
  def test_children_get_utf8_and_no_bundler
    child = "print Encoding.default_external, ' ', ENV['BUNDLE_GEMFILE'].inspect"
    script = "require 'bundler/setup'; require #{File.expand_path("../pico.rb", __dir__).inspect}; " \
             "print Pico::Shell.new.capture(RbConfig.ruby, '-e', #{child.inspect})"
    env = { "LANG" => nil, "LC_ALL" => nil, "LC_CTYPE" => nil, "RUBYOPT" => nil, "BUNDLE_GEMFILE" => File.expand_path("../../Gemfile", __dir__) }
    out, status = Open3.capture2e(env, RbConfig.ruby, "-e", script)
    assert status.success?, out
    assert_equal "UTF-8 nil", out
  end
end
