require_relative "../../test/test_helper"

class CLITest < PicoTestCase
  def pico(*argv, dir: @tmp, shell: RecordingShell.new)
    status = nil
    out, err = capture_io { status = Pico::CLI.new(shell: shell, dir: dir, env: {}, platform: "x86_64-linux").run(argv) }
    [status, out, err]
  end

  def test_usage_errors_exit_2
    [[], ["nosuch"], ["new"], ["new", "a", "b"], ["new", "A"], ["lock", "x"], ["run"], ["test", "-j", "x"], ["test", "-j", "0"], ["test", "a", "b"]].each do |argv|
      assert_equal 2, pico(*argv).first, argv.inspect
    end
  end

  def test_help_exits_0
    status, out, = pico("--help")
    assert_equal 0, status
    assert_includes out, "pico new NAME"
  end

  def test_new_prints_the_next_steps
    status, out, = pico("new", "blink")
    assert_equal 0, status
    assert_includes out, "cd blink"
    assert_includes out, "pico test"
  end

  def test_errors_go_to_stderr_with_their_status
    shell = RecordingShell.new { raise Pico::Error.new("boom", status: 7) }
    status, out, err = pico("run", write("a.rb"), dir: project.root, shell: shell)
    assert_equal [7, "", "pico: boom\n"], [status, out, err]
  end

  def test_a_changed_revision_or_source_asks_for_a_new_lock_before_any_fetch
    settings = File.join(project.root, "pico.yml")
    original = File.read(settings)
    [original.sub(/9ac66c\h+/, "f" * 40), original.sub("picoruby/picoruby.git", "me/picoruby.git")].each do |text|
      File.write(settings, text)
      shell = RecordingShell.new
      status, _, err = pico("test", dir: project_root = File.dirname(settings), shell: shell)
      assert_equal 1, status, project_root
      assert_includes err, "pico lock"
      assert_empty shell.calls
    end
  end

  def test_a_filter_that_matches_nothing_is_an_error
    shell = RecordingShell.new
    status, _, err = pico("test", "nosuch", dir: project.root, shell: shell)
    assert_equal 1, status
    assert_includes err, "nosuch"
    assert_empty shell.calls
  end

  def test_rake_needs_the_vm
    status, _, err = pico("rake", "-T", dir: project.root)
    assert_equal 1, status
    assert_includes err, "pico test"
  end
end
