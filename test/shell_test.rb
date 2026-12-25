require "pico_test_helper"

class ShellTest < PicoCase
  def setup
    super
    @shell = Pico::Shell.new
  end

  def test_run
    @shell.run("sh", "-c", 'test "$A" = "b  c" && test "$PWD" = /', env: { "A" => "b  c" }, chdir: "/", quiet: true)
    assert_error("失敗しました", 3) { @shell.run("sh", "-c", "exit 3", quiet: true) }
    assert_error("nosuch が見つかりません", 127) { @shell.run("nosuch", "a", quiet: true) }
  end

  def test_capture_passes_arguments_as_they_are
    text = %q(a 'b' "c" $HOME * \\ `x`)
    assert_equal text, @shell.capture("printf", "%s", text)
    assert_equal "it's", @shell.capture("sh", "-c", 'printf %s "$A"', env: { "A" => "it's" })
    assert_equal "none", @shell.capture("sh", "-c", 'printf %s "${HOME-none}"', env: { "HOME" => nil })
    assert_error("失敗しました") { @shell.capture("false") }
  end

  def test_try
    assert_equal "/\n", @shell.try("pwd", chdir: "/")
    assert_nil @shell.try("false")
    assert_nil @shell.try("nosuch")
  end

  def test_exec
    status, out = sh(%q(RUBYLIB="$RUBYLIB" "$RUBY" -e 'require "pico"; Pico::Shell.new.exec("sh", "-c", "echo $A $PWD; exit 4", env: { "A" => "1" }, chdir: "/")'))
    assert_equal [4, "1 /\n"], [status, out]
  end
end
