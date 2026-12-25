require_relative "../../test/test_helper"

class LockTest < PicoTestCase
  TEMPLATE = File.join(Pico::Scaffold::TEMPLATES, "pico.lock")

  def test_round_trips_the_template_byte_for_byte
    assert_equal File.read(TEMPLATE), Pico::Lock.load(TEMPLATE).dump
  end

  def test_template_pins_agree_with_each_other
    lock = Pico::Lock.load(TEMPLATE)
    config = File.read(File.join(Pico::Scaffold::TEMPLATES, "build_config", "host.rb"))
    pins = config.scan(/github: "([^"]+)".*checksum_hash: "(\h+)"/).to_h { |repo, sha| [File.basename(repo), sha] }
    assert_equal pins, lock.gems.transform_values { |gem| gem["revision"] }
    settings = YAML.safe_load_file(File.join(Pico::Scaffold::TEMPLATES, "pico.yml"))
    assert_equal settings["picoruby"].values_at("source", "revision"), [lock.source, lock.revision]
  end

  def test_all_digit_revision_stays_a_string
    digits = "0123456701234567012345670123456701234567"
    file = write("pico.lock", Pico::Lock.new(picoruby: { "source" => "s", "revision" => digits }, gems: {}).dump)
    assert_equal digits, Pico::Lock.load(file).revision
  end

  def test_differences_name_changed_added_and_removed_entries
    old = Pico::Lock.new(picoruby: { "revision" => "a" }, gems: { "x" => { "revision" => "1" }, "y" => { "revision" => "1" } })
    new = Pico::Lock.new(picoruby: { "revision" => "a" }, gems: { "x" => { "revision" => "2" }, "z" => { "revision" => "1" } })
    assert_equal ["x: 1 -> 2", "y: 1 -> 無し", "z: 無し -> 1"], old.differences(new)
    assert_empty old.differences(old)
  end

  def test_missing_or_broken_file_is_an_error
    assert_raises(Pico::Error) { Pico::Lock.load(File.join(@tmp, "pico.lock")) }
    assert_raises(Pico::Error) { Pico::Lock.load(write("pico.lock", "- a\n")) }
    assert_raises(Pico::Error) { Pico::Lock.load(write("pico.lock", "a: [\n")) }
  end
end
