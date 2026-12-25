require "pico_test_helper"

class CLITest < PicoCase
  VM = [RbConfig.ruby, "--version"]
  LOCKED = "picoruby 4.1.0 (2026-12-25T05:31:22Z 09dbb9d0) RITE0400\n"
  CRUBY = { ["ruby", "-e", "print RUBY_ENGINE"] => "ruby" }

  def setup
    super
    @shell = RecordingShell.new({ VM => LOCKED })
  end

  def cli(*argv, dir: "#{@tmp}/blink")
    Pico::CLI.new(shell: @shell, dir: dir, env: { "LANG" => "C.UTF-8" }.merge(@env || {})).run(argv)
  end

  def test_usage
    [[], ["nosuch"], ["new"], ["build", "x"]].each { |argv| assert_equal 2, cli(*argv, dir: @tmp) }
    project
    [["run"], ["test", "a", "b"], ["test", "-j"], ["test", "-j", "0"], ["test", "--x"],
     ["test", "--vm"], ["test", "--vm", "host"], ["run", "--vm", "wasm"], ["run", "--vm", "x", "main.rb"]].each { |argv| assert_equal 2, cli(*argv) }
    assert_equal 0, cli("help")
  end

  def test_run_and_console
    root = project.root
    assert_equal 0, cli("run", "main.rb", "-x", "a b")
    assert_equal [RbConfig.ruby, "-I", "#{root}/mrblib", "#{root}/main.rb", "-x", "a b"], @shell.calls.last[:argv]
    assert_equal 0, cli("console")
    assert_equal [File.join(File.dirname(RbConfig.ruby), "picoirb"), "-I", "#{root}/mrblib"], @shell.calls.last[:argv]
    assert_equal 1, cli("run", "nosuch.rb")
  end

  def test_rake_runs_the_locked_picorake_on_the_locked_vm
    dir = File.join(project.root, ".pico", "picorake")
    write("blink/.pico/picorake/.git")
    git = ["git", "-C", dir]
    @shell = RecordingShell.new({
      VM => LOCKED, git + ["rev-parse", "--verify", "--quiet", "HEAD"] => Pico::Lock.default.gems["picorake"]["revision"],
      git + ["status", "--porcelain"] => "", git + ["submodule", "status", "--recursive"] => ""
    })
    assert_equal 0, cli("rake", "-T", "a b")
    call = @shell.calls.last
    assert_equal ["#{dir}/exe/picorake", "-T", "a b"], call[:argv]
    assert_equal({ "PICORUBY" => RbConfig.ruby, "PATH" => "#{ROOT}/exe" }, call[:env])
    assert_equal project_root, call[:chdir]
  end

  def project_root = "#{@tmp}/blink"

  def test_another_vm_stops_before_running
    project
    @shell = RecordingShell.new({ VM => "picoruby 4.0.6 (2026-12-03T08:52:07Z d7953f1) RITE0400\n" })
    [["run", "main.rb"], ["console"], ["test"], ["rake"]].each { |argv| assert_equal 1, cli(*argv) }
    assert_equal [], @shell.calls
  end

  def harness(name = "harness")
    @env = { "R2P2_DEV_HARNESS" => "#{@tmp}/#{name}" }
    File.chmod(0755, write("#{name}/tools/esp32/qemu_vm", "#!/bin/sh\n"))
    "#{@tmp}/#{name}/tools/esp32/qemu_vm"
  end

  def test_run_on_esp32
    root = project("rp2040").root
    vm = harness
    assert_equal 0, cli("run", "--vm", "esp32", "main.rb", "--vm", "x")
    call = @shell.calls.last
    assert_equal [vm, "#{root}/main.rb", "--vm", "x"], call[:argv]
    assert_equal({ "RUBYLIB" => "#{root}/mrblib", "PICO_PICORUBY_REVISION" => Pico::Lock.default.revision }, call[:env])
  end

  def test_esp32_needs_the_harness
    project
    assert_equal 1, cli("run", "--vm", "esp32", "main.rb")
    @env = { "R2P2_DEV_HARNESS" => @tmp }
    assert_equal 1, cli("run", "--vm", "esp32", "main.rb")
    assert_error("rake esp32:qemu:setup") { Pico::OtherVM.for("esp32", nil, @shell, { "R2P2_DEV_HARNESS" => @tmp }).command(nil) }
    assert_error("R2P2_DEV_HARNESS") { Pico::OtherVM.for("esp32", nil, @shell, {}).command(nil) }
    assert_equal [], @shell.calls
  end

  # picotest の取得は済んでいることにして、テストを始める command だけを見る
  def start_test(*args)
    checkouts = { "picotest" => Pico::Lock.default.revision,
                  "picoruby-picotest-parallel" => Pico::Lock.default.gems["picoruby-picotest-parallel"]["revision"] }
    answers = { VM => LOCKED, %w[mktemp -d] => "/tmp/nosuch-pico\n" }
    checkouts.each do |name, revision|
      write("blink/.pico/#{name}/.git")
      git = ["git", "-C", "#{project_root}/.pico/#{name}"]
      answers[git + ["rev-parse", "--verify", "--quiet", "HEAD"]] = revision
      answers[git + ["status", "--porcelain"]] = ""
    end
    @shell = RecordingShell.new(answers)
    assert_equal 0, cli("test", *args)
    @shell.calls.last
  end

  def test_test_on_esp32
    project
    vm = harness
    call = start_test("--vm", "esp32", "blink")
    assert_equal RbConfig.ruby, call[:argv][0]
    assert_equal [vm, "blink"], call[:env].values_at("RUBY", "PICO_TEST_FILTER")
    assert_true call[:env]["PICO_TEST_JOBS"].to_i <= 4
    assert_equal "9", start_test("--vm", "esp32", "-j", "9")[:env]["PICO_TEST_JOBS"]
    assert_equal RbConfig.ruby, start_test[:env]["RUBY"]
  end

  # picotest は RUBY を shell に渡す
  def test_vm_path_with_a_space_is_quoted
    project
    assert_equal "'#{harness("my harness")}'", start_test("--vm", "esp32")[:env]["RUBY"]
  end

  def test_wasm_needs_node
    project
    assert_equal 127, cli("run", "--vm", "wasm", "main.rb")
    assert_equal [], @shell.calls
  end

  def test_yml_and_lock_disagree
    project
    write("blink/pico.yml", "target: host\npicoruby: 4.2.0\n")
    assert_equal 1, cli("run", "main.rb")
    assert_equal [], @shell.calls
  end

  def test_nothing_to_build_or_flash
    project
    assert_equal 0, cli("build")
    assert_equal 1, cli("flash")
    assert_equal [], @shell.calls
  end

  def test_gemfile_goes_through_bundler
    root = project.root
    write("blink/Gemfile")
    @shell = RecordingShell.new(CRUBY)
    assert_equal 0, cli("build")
    assert_equal 0, cli("run", "main.rb", "a")
    assert_equal [%w[bundle install], %w[bundle picoruby build],
                  ["bundle", "picoruby", "exec", "ruby", "-I", "#{root}/mrblib", "#{root}/main.rb", "a"]],
                 @shell.calls.map { |call| call[:argv] }
    assert_equal [{ "PICORUBY" => nil }], @shell.calls.map { |call| call[:env] }.uniq
  end

  def test_build_config_needs_a_build_first
    project
    write("blink/build_config/host.rb")
    [["run", "main.rb"], ["test"]].each { |argv| assert_equal 1, cli(*argv) }
    assert_equal [], @shell.calls
  end
end
