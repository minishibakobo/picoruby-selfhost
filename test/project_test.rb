require "pico_test_helper"

class ProjectTest < PicoCase
  def test_finds_the_root_from_below
    root = project.root
    assert_equal root, Pico::Project.find("#{root}/mrblib").root
    assert_error("pico.yml がありません") { Pico::Project.find(@tmp) }
  end

  # 4.1 は YAML では小数になる
  def test_version_needs_three_numbers
    ["4.1", "master", "", "[4.1.0]"].each do |version|
      write("pico.yml", "picoruby: #{version}\n")
      assert_error("3つの数字") { Pico::Project.new(@tmp) }
    end
  end

  # target を書いた古い pico.yml も、そのまま使える
  def test_a_leftover_target_is_ignored
    write("pico.yml", "target: esp32\npicoruby: 4.1.0\n")
    assert_equal "4.1.0", Pico::Project.new(@tmp).version
  end
end
