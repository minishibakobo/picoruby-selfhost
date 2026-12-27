module Pico
  # .pico/ の下に置く、ロックした commit の checkout
  class Checkout
    attr_reader :dir

    # keep は、取った checkout の写しを commit ごとに残す directory。同じ commit を使うほかの project が、取り直さずに済む
    def initialize(dir, shell, keep: nil)
      @dir = dir
      @shell = shell
      @keep = keep
    end

    # only を渡すと、その directory だけを取る
    def fetch(source, revision, only: nil)
      return verify(revision, only) if head == revision
      return start_from_copy(source, revision) if @keep && !File.exist?(@dir) && usable_copy?(revision)

      if File.exist?(File.join(@dir, ".git"))
        verify_clean
        git("remote", "set-url", "origin", source)
      else
        @shell.run("git", "init", "--quiet", @dir)
        git("remote", "add", "origin", source)
        git("sparse-checkout", "set", only) if only
      end
      git("fetch", "--quiet", "--depth", "1", *(only ? ["--filter=blob:none"] : []), "origin", revision)
      git("checkout", "--quiet", revision)
      verify(revision, only)
      keep_copy(revision) if @keep
    end

    # git の commit は中身のハッシュなので、HEAD と「変更が無いこと」で中身まで確かめたことになる
    def verify(revision, only = nil)
      # 途中で切れた取得の続きもここで揃う
      git("submodule", "update", "--init", "--depth", "1", "--recursive") if only.nil? && submodules_missing?
      verify_clean
      raise Error, "#{@dir} の commit が #{revision} になりません" unless head == revision
    end

    def verify_clean
      changes = @shell.capture("git", "-C", @dir, "status", "--porcelain")
      return if changes.empty?

      raise Error, "#{@dir} がロックした commit から変わっています。残す変更が無ければ .pico を消してやり直してください\n" +
                   changes.lines.first(10).join
    end

    def entry
      { "source" => @shell.capture("git", "-C", @dir, "remote", "get-url", "origin").strip, "revision" => head }
    end

    private

    def copy(revision) = File.join(@keep, revision)

    # 変わってしまった写しは捨てる。取り直した物がまた写しになる
    def usable_copy?(revision)
      return false unless File.exist?(copy(revision))
      return true if @shell.try("git", "-C", copy(revision), "status", "--porcelain") == ""

      @shell.run("rm", "-rf", copy(revision))
      false
    end

    def start_from_copy(source, revision)
      @shell.run("mkdir", "-p", File.dirname(@dir))
      copy_tree(copy(revision), @dir)
      git("remote", "set-url", "origin", source)
      verify(revision)
    end

    # 途中で切れた写しを使わないよう、できてから名前を付ける。ほかの project が先に置いていれば、それを使う
    def keep_copy(revision)
      return if File.exist?(copy(revision))

      part = "#{copy(revision)}.#{Process.pid}"
      @shell.run("mkdir", "-p", @keep)
      copy_tree(@dir, part)
      File.rename(part, copy(revision))
    rescue SystemCallError
      @shell.run("rm", "-rf", part)
    end

    # 中身を共有する写しにできる disk では、場所も時間も取らない
    def copy_tree(from, to)
      share = @shell.capture("uname").strip == "Darwin" ? ["-Rc"] : ["-R", "--reflink=auto"]
      @shell.run("cp", *share, from, to)
    end

    def git(*args) = @shell.run("git", "-C", @dir, *args)

    # .git が無い dir では、git は外側の repo を見る
    def head
      return unless File.exist?(File.join(@dir, ".git"))

      @shell.try("git", "-C", @dir, "rev-parse", "--verify", "--quiet", "HEAD")&.strip
    end

    def submodules_missing?
      @shell.capture("git", "-C", @dir, "submodule", "status", "--recursive").lines.any? { |line| line.start_with?("-") }
    end
  end
end
