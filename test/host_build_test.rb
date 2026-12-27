require "pico_test_helper"

class HostBuildTest < PicoCase
  def ccache(answers, env = {}) = Pico::HostBuild.ccache(RecordingShell.new(answers), "/p/.pico/picoruby", env)

  FOUND = { %w[ccache --version] => "ccache version 4.12\n" }

  # project の場所が違っても当たるように、path は checkout からの相対で比べる
  def test_compiles_through_ccache
    assert_equal({ "CC" => "ccache gcc", "CCACHE_BASEDIR" => "/p/.pico/picoruby", "CCACHE_NOHASHDIR" => "1", "CCACHE_COMPILERCHECK" => "content" }, ccache(FOUND))
    assert_equal "ccache clang", ccache(FOUND, "CC" => "clang")["CC"]
  end

  def test_leaves_the_compiler_as_it_is
    assert_equal({}, ccache({}))
    assert_equal({}, ccache(FOUND, "CC" => "ccache cc"))
  end
end
