require "pico_test_helper"

class CRubyTest < PicoCase
  ENGINE = ["ruby", "-e", "print RUBY_ENGINE"]

  def cruby_env(answers, env = { "LANG" => "C.UTF-8" })
    Pico::CRuby.env(RecordingShell.new({ ENGINE => "ruby" }.merge(answers)), "/", env)
  end

  def test_leaves_a_cruby_as_it_is
    assert_equal({}, cruby_env({}))
    assert_equal({}, cruby_env({ %w[rbenv version-name] => "4.0.10\n", %w[rbenv global] => "3.4.0\n" }))
  end

  def test_steps_out_of_picoruby
    rbenv = { %w[rbenv version-name] => "picoruby-4.1.0\n", %w[rbenv global] => "4.0.10\n3.4.0\n" }
    assert_equal({ "RBENV_VERSION" => "4.0.10" }, cruby_env(rbenv))
    assert_equal({ "RBENV_VERSION" => "3.4.0" }, cruby_env(rbenv, { "LANG" => "C.UTF-8", "PICO_CRUBY" => "3.4.0" }))
  end

  def test_leaves_out_the_bin_that_the_shim_of_picoruby_added
    rbenv = { %w[rbenv version-name] => "picoruby-4.1.0\n", %w[rbenv global] => "4.1.0\n" }
    path = "/r/versions/picoruby-4.1.0/bin:/r/libexec:/r/shims:/usr/bin"
    assert_equal({ "RBENV_VERSION" => "4.1.0", "PATH" => "/r/libexec:/r/shims:/usr/bin" }, cruby_env(rbenv, { "LANG" => "C.UTF-8", "PATH" => path }))
    assert_equal({}, cruby_env({}, { "LANG" => "C.UTF-8", "PATH" => "/r/versions/4.1.0/bin:/r/shims" }))
  end

  def test_finds_the_cruby_behind_the_shim
    fakes = {
      "versions/picoruby-4.1.0/bin/ruby" => "printf mruby",
      "shims/ruby" => "printf ruby",
      "shims/rake" => "ruby >#{@tmp}/ran",
    }
    fakes.each { |path, body| system("chmod", "+x", write(path, "#!/bin/sh\n#{body}\n")) }
    bins = ["versions/picoruby-4.1.0/bin", "shims"].map { |dir| File.join(@tmp, dir) }
    shell = Pico::Shell.new
    before = ENV["PATH"]
    ENV["PATH"] = (bins + ["/usr/bin", "/bin"]).join(":")
    env = Pico::CRuby.env(shell, @tmp, { "LANG" => "C.UTF-8", "PATH" => "#{ENV["PATH"]}" })
    shell.run("rake", env: env, chdir: @tmp, quiet: true)
    assert_equal "ruby", File.read(File.join(@tmp, "ran"))
  ensure
    ENV["PATH"] = before
  end

  def test_locale
    assert_equal({ "LC_ALL" => "C.UTF-8" }, cruby_env({}, {}))
    assert_equal({ "LC_ALL" => "C.UTF-8" }, cruby_env({}, { "LC_ALL" => "C", "LANG" => "ja_JP.UTF-8" }))
  end

  def test_missing
    assert_error("PICO_CRUBY", 127) { cruby_env({ ENGINE => nil }) }
    assert_error("PICO_CRUBY", 127) { cruby_env({ ENGINE => "mruby" }) }
  end
end
