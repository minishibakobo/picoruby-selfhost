require "digest"
require "fileutils"

module Pico
  # .pico/picoruby: ロックした commit の PicoRuby と、build_config/host.rb で作る VM
  class Checkout
    SHA = /\A[0-9a-f]{40}\z/

    def initialize(project, shell)
      @project = project
      @shell = shell
      @dir = project.path(".pico", "picoruby")
    end

    def resolve(source, revision)
      return revision if revision.match?(SHA)

      # 注釈付き tag は ^{} の行が commit を指すので先に見る
      refs = ["refs/tags/#{revision}^{}", "refs/tags/#{revision}", "refs/heads/#{revision}"]
      found = @shell.capture("git", "ls-remote", source, *refs).lines.to_h { |line| line.split.reverse }
      refs.filter_map { |ref| found[ref] }.first or
        raise Error, "#{source} に #{revision} がありません (commit は40桁で書きます)"
    end

    def fetch(source, revision)
      if File.exist?(File.join(@dir, ".git"))
        verify_clean(@dir)
      else
        FileUtils.mkdir_p(File.dirname(@dir))
        @shell.run("git", "clone", "--quiet", "--no-checkout", "--depth", "1", source, @dir)
      end
      if head(@dir) != revision || !populated?
        git("remote", "set-url", "origin", source)
        git("fetch", "--quiet", "--depth", "1", "origin", revision)
        git("checkout", "--quiet", revision)
      end
      git("submodule", "update", "--init", "--depth", "1", "--recursive") if submodules_missing?
      verify_clean(@dir)
      raise Error, "#{@dir} の commit が #{revision} になりません" unless head(@dir) == revision
      raise Error, "#{@dir} の submodule が揃いません" if submodules_missing?
    end

    def build(revision)
      discard_stale_build(revision)
      @shell.run("rake", env: { "MRUBY_CONFIG" => @project.build_config }, chdir: @dir)
    end

    # build が実際に使ったものを読み取る
    def record(source, revision)
      version = File.read(File.join(@dir, "include", "version.h"))[/PICORUBY_VERSION\s+"([^"]+)"/, 1]
      gems = Dir[File.join(@dir, "build", "repos", "host", "*")].select { |dir| File.exist?(File.join(dir, ".git")) }.to_h do |dir|
        verify_clean(dir)
        origin = @shell.capture("git", "-C", dir, "remote", "get-url", "origin").strip
        [File.basename(dir), { "source" => origin, "revision" => head(dir) }]
      end
      Lock.new(picoruby: { "source" => source, "revision" => revision, "version" => version }, gems: gems)
    end

    private

    # mruby は clone 済みの gem を取り直さないので、checksum_hash を変えても前の commit のまま build が通る
    def discard_stale_build(revision)
      stamp = @project.path(".pico", "stamp")
      inputs = Digest::SHA256.hexdigest("#{revision}\0#{File.binread(@project.build_config)}")
      return if File.file?(stamp) && File.read(stamp) == inputs

      # build/.gitignore は PicoRuby が追跡している file なので残す (glob は dotfile を拾わない)
      FileUtils.rm_rf(Dir[File.join(@dir, "build", "*")])
      File.write(stamp, inputs)
    end

    def git(*args) = @shell.run("git", "-C", @dir, *args)
    def head(dir) = @shell.capture("git", "-C", dir, "rev-parse", "HEAD").strip

    # clone --no-checkout の直後は HEAD が合っていても file が無い
    def populated? = File.file?(File.join(@dir, "Rakefile"))

    def submodules_missing?
      @shell.capture("git", "-C", @dir, "submodule", "status", "--recursive").lines.any? { |line| line.start_with?("-") }
    end

    def verify_clean(dir)
      changes = @shell.capture("git", "-C", dir, "status", "--porcelain")
      return if changes.empty?

      raise Error, "#{dir} がロックした commit から変わっています。残す変更が無ければ #{@project.path(".pico")} を消してやり直してください\n" \
                   "#{changes.lines.first(10).join}"
    end
  end
end
