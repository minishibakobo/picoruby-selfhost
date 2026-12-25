require_relative "../../test/test_helper"

class ScaffoldTest < PicoTestCase
  def test_creates_a_project_without_leftover_placeholders
    created = Pico::Scaffold.new("blink_led", @tmp).create
    assert_equal %w[.gitignore Gemfile Rakefile build_config/host.rb main.rb mrbgem.rake mrblib/blink_led.rb pico.lock pico.yml test/blink_led_test.rb],
                 created.sort
    created.each do |file|
      path = File.join(@tmp, "blink_led", file)
      refute_match(/__name__/i, File.read(path), file)
      next unless file.match?(/\.r(b|ake)\z|file\z/)
      assert system(RbConfig.ruby, "-c", path, out: File::NULL), file
    end
    assert_includes File.read(File.join(@tmp, "blink_led", "mrblib/blink_led.rb")), "class BlinkLed\n"
    assert_equal "blink_led", Pico::Project.new(File.join(@tmp, "blink_led")).name
  end

  def test_rejects_names_that_are_not_ruby_file_names
    ["Blink", "1x", "a-b", "a/b", "../x", "a\nb", ""].each do |name|
      assert_equal 2, assert_raises(Pico::Error, name) { Pico::Scaffold.new(name, @tmp) }.status
    end
  end

  def test_never_writes_into_an_existing_directory
    write("blink/keep", "mine")
    assert_raises(Pico::Error) { Pico::Scaffold.new("blink", @tmp).create }
    assert_equal ["keep"], Dir.children(File.join(@tmp, "blink"))
  end
end
