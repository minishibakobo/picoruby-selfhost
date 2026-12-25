require "pico_test_helper"
require "digest"
require "base64"

class WasmTest < PicoCase
  REVISION = "0123456789abcdef0123456789abcdef01234567"

  # npm の package と同じ形の tgz を作り、それを指す pico.lock の中身を返す
  def lock(built_from = REVISION, integrity: nil)
    write("npm/package/dist/picoruby.wasm", "\0asm picoruby 4.1.0 (2026-12-25 revision #{built_from[0, 8]})")
    system("tar", "-czf", "#{@tmp}/w.tgz", "-C", "#{@tmp}/npm", "package")
    integrity ||= "sha512-" + Base64.strict_encode64(Digest::SHA512.digest(File.binread("#{@tmp}/w.tgz")))
    Pico::Lock.new({ "version" => "4.1.0", "revision" => REVISION }, {},
                   { "version" => "4.1.0", "source" => "file://#{@tmp}/w.tgz", "integrity" => integrity })
  end

  def fetch(lock) = Pico::Wasm.new(project, Pico::Shell.new).fetch(lock)

  def test_fetch
    locked = lock
    dist = fetch(locked)
    assert_true File.file?("#{dist}/picoruby.wasm")
    system("rm", "#{@tmp}/w.tgz")
    assert_equal dist, Pico::Wasm.new(Pico::Project.new("#{@tmp}/blink"), Pico::Shell.new).fetch(locked)
  end

  def test_wrong_integrity_stops_before_unpacking
    assert_error("チェックサム") { fetch(lock(integrity: "sha512-AAAA")) }
    assert_false Dir.exist?("#{@tmp}/blink/.pico/wasm/package")
  end

  def test_another_picoruby_stops
    assert_error("commit") { fetch(lock("f" * 40)) }
    # 2回目に、確かめ終わった物として使わない
    assert_error("commit") { Pico::Wasm.new(Pico::Project.new("#{@tmp}/blink"), Pico::Shell.new).fetch(lock("f" * 40)) }
  end

  def test_lock_without_the_entry
    assert_error("pico lock") { fetch(Pico::Lock.new({}, {}, nil)) }
  end

  def test_registry
    url = "https://registry.npmjs.org/@picoruby/wasm-wasi/9.9.9"
    curl = ["curl", "-sSL", "-w", "\n%{http_code}", url]
    found = RecordingShell.new({ curl => %({"dist":{"tarball":"https://x/y.tgz","integrity":"sha512-abc"}}\n200) })
    assert_equal({ "version" => "9.9.9", "source" => "https://x/y.tgz", "integrity" => "sha512-abc" }, Pico::Wasm.entry("9.9.9", found))
    assert_equal nil, Pico::Wasm.entry("9.9.9", RecordingShell.new({ curl => "{}\n404" }))
    assert_error("500") { Pico::Wasm.entry("9.9.9", RecordingShell.new({ curl => "oops\n500" })) }
  end
end
