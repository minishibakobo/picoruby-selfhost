require "digest"

module Pico
  # build_config/host.rb がある project の VM。C 拡張の mrbgem を足す時だけ使う
  class HostBuild
    KEEP = File.join(ENV["XDG_CACHE_HOME"] || File.join(ENV["HOME"], ".cache"), "pico", "picoruby")

    # 同じ source の compile を、project をまたいで使い回す。ccache が無ければ何も変えない
    def self.ccache(shell, dir, env = ENV)
      return {} if env["CC"].to_s.include?("ccache") || shell.try("ccache", "--version").nil?

      { "CC" => "ccache #{env["CC"] || "gcc"}", "CCACHE_BASEDIR" => dir, "CCACHE_NOHASHDIR" => "1", "CCACHE_COMPILERCHECK" => "content" }
    end

    def initialize(project, shell)
      @project = project
      @shell = shell
      @dir = project.path(".pico", "picoruby")
    end

    def build(lock)
      Checkout.new(@dir, @shell, keep: KEEP).fetch(lock.source, lock.revision)
      env = CRuby.env(@shell, @dir).merge(HostBuild.ccache(@shell, @dir))
      discard_stale_build(lock)
      @shell.run("rake", env: env.merge("MRUBY_CONFIG" => @project.build_config), chdir: @dir)
    end

    # build が実際に使った、git から取った gem
    def gems
      Dir[File.join(@dir, "build", "repos", "host", "*")].select { |dir| File.exist?(File.join(dir, ".git")) }.map do |dir|
        checkout = Checkout.new(dir, @shell)
        checkout.verify_clean
        [File.basename(dir), checkout.entry]
      end.to_h
    end

    def vm(lock)
      path = File.join(@dir, "build", "host", "bin", "picoruby")
      return path if File.executable?(path) && File.file?(stamp) && File.read(stamp) == inputs(lock)

      raise Error, "build_config/host.rb の VM がまだ無いか、作った時から変わっています。pico build を回してください"
    end

    private

    def stamp = @project.path(".pico", "stamp")
    def inputs(lock) = Digest::SHA256.hexdigest("#{lock.revision}\n#{File.read(@project.build_config)}")

    # mruby は clone 済みの gem を取り直さないので、checksum_hash を変えても前の commit のまま build が通る
    def discard_stale_build(lock)
      return if File.file?(stamp) && File.read(stamp) == inputs(lock)

      # build/.gitignore は PicoRuby が追跡している file なので残す (glob は dotfile を拾わない)
      built = Dir[File.join(@dir, "build", "*")]
      @shell.run("rm", "-rf", *built) unless built.empty?
      File.write(stamp, inputs(lock))
    end
  end
end
