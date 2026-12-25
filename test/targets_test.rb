require "pico_test_helper"

class TargetsTest < PicoCase
  MAC = "arm64-Darwin"
  CRUBY = { ["ruby", "-e", "print RUBY_ENGINE"] => "ruby" }

  def setup
    super
    write("tools/Rakefile")
    @tools = "#{@tmp}/tools"
    @app = write("app.rb")
    @shell = RecordingShell.new(CRUBY)
  end

  def target(name, platform: MAC, env: nil)
    env ||= { "R2P2_DEV_HARNESS" => @tools, "R2P2_DARWIN" => @tools, "LANG" => "ja_JP.UTF-8" }
    system("rm", "-rf", "#{@tmp}/blink")
    Pico::Targets.for(project(name), @shell, env: env, platform: platform)
  end

  def assert_call(argv, env = {})
    assert_equal({ argv: argv, env: env, chdir: @tools }, @shell.calls.last)
  end

  def test_boards
    { "rp2040" => %w[setup rp2040:setup rp2040:build], "esp32" => ["esp32:setup", "container:rake[esp32:build]"] }.each do |name, tasks|
      board = target(name)
      board.build
      assert_call(%w[bundle exec rake] + tasks)
      board.run(@app, [])
      assert_call(["bundle", "exec", "rake", "#{name}:run[#{@app},20]"])
      board.run(@app, ["5"])
      assert_call(["bundle", "exec", "rake", "#{name}:run[#{@app},5]"])
      board.flash
      assert_call(["bundle", "exec", "rake", "#{name}:flash"])
      assert_error("console") { board.console }
      assert_error("SECONDS", 2) { board.run(@app, ["0"]) }
      assert_error("ありません") { board.run("nosuch.rb", []) }
      assert_error("rake の引数") { board.run(write("a,b.rb"), []) }
    end
  end

  def test_darwin
    darwin = target("darwin")
    darwin.build
    assert_call(%w[rake setup macos:build])
    darwin.run(@app, [])
    assert_call(%w[rake macos:run], { "APP" => @app })
    darwin.console
    assert_call(%w[rake macos:run], { "APP" => nil })
    assert_error("焼く") { darwin.flash }
    assert_error("引数", 2) { darwin.run(@app, ["a"]) }
  end

  def test_needs_a_mac_and_a_checkout
    %w[rp2040 esp32 darwin].each do |name|
      assert_error("macOS") { target(name, platform: "x86_64-Linux").build }
      assert_error("R2P2_") { target(name, env: {}).build }
      assert_error("Rakefile") { target(name, env: { "R2P2_DEV_HARNESS" => @tmp, "R2P2_DARWIN" => @tmp }).build }
    end
    assert_equal [], @shell.calls
  end
end
