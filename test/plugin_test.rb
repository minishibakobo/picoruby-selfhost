require "pico_test_helper"

# 本物の git の repo を plugin の取得元にして、書く、ロックする、動かす、までを通す
class PluginTest < PicoCase
  def setup
    super
    project
    @root = "#{@tmp}/blink"
    @source = "#{@tmp}/hello-plugin"
    publish("#!/bin/sh\necho \"hello $*\"\necho \"root=$PICO_ROOT vm=$($PICORUBY -e 'print RUBY_ENGINE') in=$(pwd)\"\nexit ${1:-0}\n")
  end

  # plugin の repo に commit を1つ足し、その SHA を返す
  def publish(script, name = "hello")
    file = write("hello-plugin/exe/pico-#{name}", script)
    File.chmod(0755, file)
    status, out = sh("cd '#{@source}' && git init -q -b main . && git add -A && " \
                     "git -c user.name=t -c user.email=t@example.com commit -q -m x && git rev-parse HEAD")
    assert_equal 0, status
    out.lines.last.strip
  end

  def declare(plugins = "  hello: #{@source}\n")
    write("blink/pico.yml", "target: host\npicoruby: 4.1.0\nplugins:\n#{plugins}")
  end

  def run_pico(*args) = pico(*args.map { |arg| "'#{arg}'" }, dir: @root)

  def test_runs_the_locked_commit
    first = publish("#!/bin/sh\necho first\n")
    declare
    status, out = run_pico("lock")
    assert_equal [0, true], [status, out.include?("pico.lock")]
    assert_true File.read("#{@root}/pico.lock").include?(first)
    publish("#!/bin/sh\necho second\n")
    assert_true run_pico("hello")[1].include?("first")
    # ほかの理由で pico lock を回しても、plugin は進まない
    run_pico("lock")
    assert_true run_pico("hello")[1].include?("first")
    assert_equal 0, run_pico("lock", "hello")[0]
    assert_true run_pico("hello")[1].include?("second")
  end

  def test_passes_arguments_environment_and_status
    declare
    run_pico("lock")
    status, out = run_pico("hello", "3", "a b")
    assert_equal 3, status
    assert_true out.include?("hello 3 a b\n")
    assert_true out.include?("root=#{@root} vm=mruby in=#{@root}\n")
  end

  def test_undeclared_and_unlocked_plugins_do_not_run
    status, out = run_pico("hello")
    assert_equal [2, true], [status, out.include?("plugins")]
    declare
    status, out = run_pico("hello")
    assert_equal [1, true], [status, out.include?("pico lock")]
  end

  def test_a_changed_source_stops_until_it_is_locked
    declare
    run_pico("lock")
    declare("  hello: https://example.com/other.git\n")
    status, out = run_pico("hello")
    assert_equal [1, true], [status, out.include?("pico lock")]
  end

  def test_a_repository_without_the_command_is_not_locked
    declare("  other: #{@source}\n")
    before = File.read("#{@root}/pico.lock")
    status, out = run_pico("lock")
    assert_equal [1, true], [status, out.include?("exe/pico-other")]
    assert_equal before, File.read("#{@root}/pico.lock")
  end

  def test_names_and_sources
    declare("  spinel: minishibakobo/spinel-mrbgem\n")
    assert_equal({ "spinel" => "https://github.com/minishibakobo/spinel-mrbgem.git" }, Pico::Project.new(@root).plugins)
    declare("  test: a/b\n")
    assert_error("組み込み") { Pico::Project.new(@root) }
    declare("  A_b: a/b\n")
    assert_error("名前") { Pico::Project.new(@root) }
    declare("  - a/b\n")
    assert_error("plugins") { Pico::Project.new(@root) }
  end

  # pico.yml の間違いを「コマンドが無い」と取り違えない
  def test_a_mistake_in_pico_yml_is_reported_as_it_is
    declare("  test: a/b\n")
    status, out = run_pico("hello")
    assert_equal [1, true, false], [status, out.include?("組み込み"), out.include?("ありません")]
  end

  def test_the_names_kept_for_pico_are_the_commands_in_the_usage
    commands = Pico::CLI::USAGE.scan(/^  pico ([a-z]+)/).flatten.uniq
    assert_equal (commands + ["help"]).sort, Pico::Project::COMMANDS.sort
  end

  def test_help_lists_the_plugins
    declare
    assert_true run_pico("help")[1].include?("pico hello")
  end
end
