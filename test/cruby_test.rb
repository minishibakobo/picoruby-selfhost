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

  def test_locale
    assert_equal({ "LC_ALL" => "C.UTF-8" }, cruby_env({}, {}))
    assert_equal({ "LC_ALL" => "C.UTF-8" }, cruby_env({}, { "LC_ALL" => "C", "LANG" => "ja_JP.UTF-8" }))
  end

  def test_missing
    assert_error("PICO_CRUBY", 127) { cruby_env({ ENGINE => nil }) }
    assert_error("PICO_CRUBY", 127) { cruby_env({ ENGINE => "mruby" }) }
  end
end
