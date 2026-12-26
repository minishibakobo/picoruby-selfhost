require "pico_test_helper"

class ScaffoldTest < PicoCase
  def test_create
    files = Pico::Scaffold.new("blink_led", @tmp).create
    assert_equal %w[.gitignore .ruby-version Rakefile main.rb mrbgem.rake mrblib/blink_led.rb pico.lock pico.yml test/blink_led_test.rb], files.sort
    text = files.map { |file| File.read(File.join(@tmp, "blink_led", file)) }.join
    assert_false text.include?("__")
    assert_true text.include?("class BlinkLed\n")
  end

  # 書き込む PicoRuby の版が、どの file でも同じこと
  def test_one_version_everywhere
    # project helper は pico.yml を書き換えるので、雛形のままの物を見る
    Pico::Scaffold.new("blink", @tmp).create
    version = Pico::Project.new("#{@tmp}/blink").version
    assert_equal version, Pico::Project.new(ROOT).version
    assert_equal version, Pico::Lock.default.version
    assert_equal "picoruby-#{version}\n", File.read("#{@tmp}/blink/.ruby-version")
    assert_equal "picoruby-#{version}\n", File.read("#{ROOT}/.ruby-version")
    assert_true File.read("#{ROOT}/exe/pico").include?(version)
  end

  def test_refuses
    %w[Blink 1a a-b ../a].each { |name| assert_error("名前", 2) { Pico::Scaffold.new(name, @tmp) } }
    project
    assert_error("既にあります") { Pico::Scaffold.new("blink", @tmp).create }
  end
end
