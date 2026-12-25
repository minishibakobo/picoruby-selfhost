require "pico_test_helper"

class LauncherTest < PicoCase
  # 偽物の PicoRuby。--version に答え、それ以外は自分の名前と引数を出す
  def fake(path, label, status = 0)
    file = write(path, "#!/bin/sh\n[ #{status} = 0 ] || exit #{status}\n[ \"$1\" = --version ] && { echo 'picoruby 4.1.0'; exit; }\necho \"#{label} $*\"\n")
    File.chmod(0755, file)
    file
  end

  def rbenv(version = "4.1.0")
    file = write("bin/rbenv", "#!/bin/sh\n[ \"$1 $2\" = \"prefix picoruby-#{version}\" ] && echo '#{@tmp}/versions/#{version}'\n")
    File.chmod(0755, file)
    fake("versions/#{version}/bin/picoruby", "rbenv-#{version}")
  end

  def launch(env = "", command = "#{ROOT}/exe/pico")
    system("mkdir", "-p", "#{@tmp}/bin")
    status, out = sh("cd '#{@tmp}' && env -i PATH='#{@tmp}/bin:/usr/bin:/bin' #{env} '#{command}' help me")
    [status, out.gsub(ROOT, "ROOT").strip]
  end

  def test_order
    fake("bin/picoruby", "path")
    assert_equal [0, "path ROOT/lib/pico/main.rb help me"], launch
    rbenv
    assert_equal [0, "rbenv-4.1.0 ROOT/lib/pico/main.rb help me"], launch
    fake("mine", "mine")
    assert_equal [0, "mine ROOT/lib/pico/main.rb help me"], launch("PICORUBY='#{@tmp}/mine'")
  end

  def test_uses_the_version_of_the_project
    write("pico.yml", "target: host\npicoruby: 9.8.7   # comment\n")
    rbenv("9.8.7")
    assert_equal [0, "rbenv-9.8.7 ROOT/lib/pico/main.rb help me"], launch
  end

  # rbenv の shim は、選ばれている版に picoruby が無くても置いてある
  def test_skips_a_shim_that_does_not_run
    fake("bin/picoruby", "shim", 127)
    status, out = launch
    assert_equal 127, status
    assert_true out.include?("rbenv install picoruby-4.1.0")
  end

  def test_picoruby_that_does_not_run_is_an_error
    fake("bin/picoruby", "path")
    status, out = launch("PICORUBY=/nosuch")
    assert_equal 127, status
    assert_true out.include?("/nosuch")
  end

  def test_through_symlinks
    fake("bin/picoruby", "path")
    File.symlink("#{ROOT}/exe/pico", "#{@tmp}/one")
    File.symlink("one", "#{@tmp}/two")
    assert_equal [0, "path ROOT/lib/pico/main.rb help me"], launch("", "#{@tmp}/two")
  end
end
