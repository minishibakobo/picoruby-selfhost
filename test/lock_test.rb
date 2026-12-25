require "pico_test_helper"

class LockTest < PicoCase
  def test_round_trip
    text = File.read(Pico::Lock::DEFAULT)
    assert_equal text, Pico::Lock.default.dump
    assert_equal text, File.read(File.join(ROOT, "pico.lock"))
  end

  def test_revision_is_a_string_even_if_all_digits
    file = write("pico.lock", "picoruby:\n  revision: #{"1" * 40}\ngems:\n  a:\n    source: b\n")
    assert_equal "1" * 40, Pico::Lock.load(file).revision
  end

  def test_differences
    lock = Pico::Lock.new({}, { "a" => { "source" => "s", "revision" => "1" } })
    assert_equal [], lock.differences({ "a" => { "source" => "s", "revision" => "1" } })
    assert_equal ["a: s 1 -> s 2", "b: 無し -> s 3"],
                 lock.differences({ "a" => { "source" => "s", "revision" => "2" }, "b" => { "source" => "s", "revision" => "3" } })
  end

  def test_unreadable
    assert_error("pico.lock がありません") { Pico::Lock.load("/nosuch") }
    assert_error("形が違います") { Pico::Lock.load(write("pico.lock", "a: 1\n")) }
  end
end
