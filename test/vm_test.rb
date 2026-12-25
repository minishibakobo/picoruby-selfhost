require "pico_test_helper"

class VMTest < PicoCase
  def verify(output)
    shell = RecordingShell.new({ ["/vm", "--version"] => output })
    Pico::VM.verify("/vm", Pico::Lock.default, shell)
  end

  def test_the_locked_picoruby
    assert_equal "/vm", verify("picoruby 4.1.0 (2026-12-25T05:31:22Z 09dbb9d0) RITE0400\n")
  end

  def test_another_version
    assert_error("rbenv install picoruby-4.1.0") { verify("picoruby 4.0.6 (2026-12-03T08:52:07Z d7953f1) RITE0400\n") }
  end

  def test_same_version_from_another_commit
    assert_error("9ac66c53") { verify("picoruby 4.1.0 (2026-12-23T09:11:13Z 9ac66c53) RITE0400\n") }
  end

  def test_something_else
    assert_error("/vm") { verify("ruby 4.0.10\n") }
    assert_error("/vm") { verify(nil) }
  end
end
