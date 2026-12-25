module Pico
  # .pico/ の下に置く、ロックした commit の checkout
  class Checkout
    attr_reader :dir

    def initialize(dir, shell)
      @dir = dir
      @shell = shell
    end

    # only を渡すと、その directory だけを取る
    def fetch(source, revision, only: nil)
      return verify(revision, only) if head == revision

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
