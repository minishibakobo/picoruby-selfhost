require "pico_test_helper"

# pico test を子 process として動かし、失敗が終了コードに出ることを見る
class RunTestsTest < PicoCase
  def run_with(test)
    project
    write("blink/test/blink_test.rb", test)
    pico("test", "blink", dir: "#{@tmp}/blink")
  end

  def test_failure
    status, out = run_with("class BlinkTest < Picotest::Test\n  def test_a = assert_equal(1, 2)\nend\n")
    assert_equal 1, status
    assert_true out.include?("failure: 1")
  end

  def test_missing_require_at_the_top
    status, out = run_with("require 'nosuch'\nclass BlinkTest < Picotest::Test\n  def test_a = assert(true)\nend\n")
    assert_equal 1, status
    assert_true out.include?("nosuch")
  end

  # picotest は test の中の LoadError を握り潰すので、shim が require を元に戻す
  def test_missing_require_inside_a_test
    status, out = run_with("class BlinkTest < Picotest::Test\n  def test_a\n    require 'nosuch'\n    assert(true)\n  end\nend\n")
    assert_equal 1, status
    assert_true out.include?("nosuch")
  end
end
