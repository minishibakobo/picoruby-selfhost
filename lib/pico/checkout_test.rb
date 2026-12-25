require_relative "../../test/test_helper"
require "open3"

# 本物の git を、tmpdir に作った repo に対して動かす。rake (mruby の build) だけ偽物
class CheckoutTest < PicoTestCase
  class GitShell < Pico::Shell
    attr_reader :builds

    def run(*argv, env: {}, chdir: Dir.pwd)
      return (@builds ||= []) << env if argv.first == "rake"

      super
    end

    private

    def announce(*) = nil
    def unbundled = yield # Bundler は下の GIT_CONFIG_* も消す
  end

  def setup
    super
    @saved = ENV.to_h
    ENV.update("GIT_CONFIG_COUNT" => "4",
               "GIT_CONFIG_KEY_0" => "protocol.file.allow", "GIT_CONFIG_VALUE_0" => "always",
               "GIT_CONFIG_KEY_1" => "user.name", "GIT_CONFIG_VALUE_1" => "test",
               "GIT_CONFIG_KEY_2" => "user.email", "GIT_CONFIG_VALUE_2" => "test@example.com",
               "GIT_CONFIG_KEY_3" => "commit.gpgsign", "GIT_CONFIG_VALUE_3" => "false")
    repo("sub", "a.c" => "1")
    @upstream = repo("upstream", "Rakefile" => "", "include/version.h" => %(#define PICORUBY_VERSION "9.8.7"\n), "build/.gitignore" => "*\n!.gitignore\n")
    git(@upstream, "submodule", "add", "--quiet", "file://#{@tmp}/sub", "lib/sub")
    @first = commit(@upstream)
    File.write(File.join(@upstream, "new"), "2")
    @second = commit(@upstream)
    @source = "file://#{@upstream}"
    @project = project
    @dir = @project.path(".pico", "picoruby")
    @shell = GitShell.new
    @checkout = Pico::Checkout.new(@project, @shell)
  end

  def teardown
    ENV.replace(@saved)
    super
  end

  def test_fetches_the_revision_with_submodules_and_moves_to_another
    @checkout.fetch(@source, @first)
    assert_equal @first, head
    assert_path_exists File.join(@dir, "lib/sub/a.c")
    refute_path_exists File.join(@dir, "new")
    @checkout.fetch(@source, @second)
    assert_equal @second, head
    @checkout.fetch("file:///nowhere", @second) # 揃っていれば network に出ない
  end

  def test_fetches_the_branch_tip_which_the_clone_already_points_at
    @checkout.fetch(@source, @second)
    assert_path_exists File.join(@dir, "new")
  end

  def test_restores_a_missing_submodule
    @checkout.fetch(@source, @first)
    git(@dir, "submodule", "deinit", "--force", "--quiet", "lib/sub")
    @checkout.fetch(@source, @first)
    assert_path_exists File.join(@dir, "lib/sub/a.c")
  end

  def test_keeps_local_changes_and_stops
    @checkout.fetch(@source, @first)
    File.write(File.join(@dir, "Rakefile"), "mine")
    assert_match ".pico", assert_raises(Pico::Error) { @checkout.fetch(@source, @second) }.message
    assert_equal "mine", File.read(File.join(@dir, "Rakefile"))
    assert_equal @first, head
  end

  def test_resolves_branches_and_annotated_tags_to_commits
    git(@upstream, "branch", "-M", "main")
    git(@upstream, "branch", "side/main", @first)
    git(@upstream, "tag", "-a", "v1", "-m", "v1", @first)
    assert_equal @second, @checkout.resolve(@source, "main")
    assert_equal @first, @checkout.resolve(@source, "v1")
    assert_equal @first, @checkout.resolve("file:///nowhere", @first)
    assert_raises(Pico::Error) { @checkout.resolve(@source, @first[0, 8]) }
  end

  def test_drops_the_old_build_only_when_an_input_changes
    @checkout.fetch(@source, @first)
    object = File.join(@dir, "build", "host", "a.o")
    build = lambda do
      FileUtils.mkdir_p(File.dirname(object))
      FileUtils.touch(object)
      @checkout.build(@first)
      File.exist?(object)
    end
    refute build.call
    assert build.call
    File.write(@project.build_config, "# changed", mode: "a")
    refute build.call
    @checkout.fetch(@source, @first) # build/.gitignore を消すと、ここで dirty になる
    assert_equal({ "MRUBY_CONFIG" => @project.build_config }, @shell.builds.last)
  end

  def test_records_what_the_build_cloned
    @checkout.fetch(@source, @first)
    gem = repo("gem", "mrbgem.rake" => "")
    git(@tmp, "clone", "--quiet", "file://#{gem}", File.join(@dir, "build/repos/host/gem"))
    lock = @checkout.record(@source, @first)
    assert_equal({ "source" => @source, "revision" => @first, "version" => "9.8.7" }, lock.picoruby)
    assert_equal({ "gem" => { "source" => "file://#{gem}", "revision" => head(gem) } }, lock.gems)
  end

  private

  def repo(name, files)
    dir = File.join(@tmp, name)
    files.each { |path, text| write("#{name}/#{path}", text) }
    git(@tmp, "init", "--quiet", dir)
    commit(dir)
    dir
  end

  def commit(dir)
    git(dir, "add", "--all", "--force")
    git(dir, "commit", "--quiet", "-m", "x")
    head(dir)
  end

  def head(dir = @dir) = git(dir, "rev-parse", "HEAD").strip

  def git(dir, *args)
    out, status = Open3.capture2e("git", "-C", dir, *args)
    assert status.success?, out
    out
  end
end
