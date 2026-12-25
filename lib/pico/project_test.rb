require_relative "../../test/test_helper"

class ProjectTest < PicoTestCase
  def test_finds_the_root_from_a_subdirectory
    root = project.root
    assert_equal root, Pico::Project.find(File.join(root, "test")).root
  end

  def test_outside_a_project_is_an_error
    assert_match "pico new", assert_raises(Pico::Error) { Pico::Project.find(@tmp) }.message
  end

  def test_unknown_target_and_missing_keys_are_errors
    assert_match "toaster", assert_raises(Pico::Error) { project("toaster") }.message
    write("p/pico.yml", "name: p\ntarget: host\n")
    assert_match "picoruby.source", assert_raises(Pico::Error) { Pico::Project.new(File.join(@tmp, "p")) }.message
  end
end
