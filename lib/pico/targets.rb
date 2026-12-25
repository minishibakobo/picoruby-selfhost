module Pico
  # target ごとの委譲。できないことは理由を言って落とす
  module Targets
    def self.for(project, shell, env: ENV, platform: RUBY_PLATFORM)
      const_get(project.target.capitalize).new(project, shell, env, platform)
    end

    class Base
      def initialize(project, shell, env, platform)
        @project = project
        @shell = shell
        @env = env
        @platform = platform
      end

      # host だけが、pico build で project の VM も作る
      def host? = false

      private

      def require_mac!(why)
        raise Error, "target #{@project.target} には macOS が要ります (#{why})" unless @platform.include?("darwin")
      end

      def harness(variable, repository)
        dir = @env[variable].to_s
        raise Error, "#{variable} に #{repository} の checkout の場所を入れてください" if dir.empty?
        raise Error, "#{variable}=#{dir} に Rakefile がありません" unless File.file?(File.join(dir, "Rakefile"))

        File.expand_path(dir)
      end

      def existing_file(file)
        path = File.expand_path(file)
        raise Error, "#{file} がありません" unless File.file?(path)

        path
      end

      # harness の vendor/picoruby が無ければ取り、commit が違えばロックに合わせる
      def sync_vendor(dir, revision)
        vendor = File.join(dir, "vendor", "picoruby")
        yield :setup unless File.exist?(vendor)
        # .git が無いと、git は外側の harness 自身を見る
        raise Error, "#{vendor} が git の checkout ではありません" unless File.exist?(File.join(vendor, ".git"))
        return if @shell.capture("git", "-C", vendor, "rev-parse", "HEAD").strip == revision

        changes = @shell.capture("git", "-C", vendor, "status", "--porcelain").lines.reject { |line| generated?(vendor, line[3..].chomp) }
        unless changes.empty?
          raise Error, "#{vendor} に変更があります。ロックした commit へ移すと消えるので止めました\n#{changes.first(10).join}"
        end
        yield :refresh
      end

      def generated?(_vendor, _path) = false
    end

    class Host < Base
      def host? = true

      def build(lock)
        @shell.run("bundle", "install", chdir: @project.root)
        @shell.run("bundle", "picoruby", "build", chdir: @project.root)
        used = @shell.capture("git", "-C", @project.path(".bundle", "picoruby", "src"), "rev-parse", "HEAD").strip
        return if used == lock.revision

        warn "pico: pico run の VM は picoruby-bundler が固定する #{used}、pico test の VM は pico.lock の #{lock.revision} です"
      end

      def run(file, args)
        @shell.exec("bundle", "picoruby", "exec", "ruby", "-I", @project.path("mrblib"), existing_file(file), *args)
      end

      def flash = raise(Error, "target host には焼く相手がありません")
      def console = raise(Error, "target host の console はまだありません (picoruby-bundler の VM で irb が動きません)")
    end

    class Board < Base
      def run(file, args)
        seconds = args.first || "20"
        raise Error.new("使い方: pico run FILE [SECONDS]", status: 2) if args.size > 1 || !seconds.match?(/\A[1-9]\d*\z/)

        path = existing_file(file)
        raise Error, "rake の引数に渡せない文字 ([ ] ,) が path にあります: #{path}" if path.match?(/[\[\],]/)

        rake("#{@project.target}:run[#{path},#{seconds}]")
      end

      def flash = rake("#{@project.target}:flash")

      def console
        raise Error, "target #{@project.target} の console はまだありません。1行ずつなら R2P2-dev-harness で\n" \
                     "  bundle exec ruby #{self.class::RSH} \"<command>\""
      end

      private

      def dir
        require_mac!("R2P2-dev-harness は ioreg で板を探します")
        harness("R2P2_DEV_HARNESS", "minishibakobo/R2P2-dev-harness")
      end

      # serialport は harness の Gemfile にある
      def rake(*args, env: {}) = @shell.run("bundle", "exec", "rake", *args, env: env, chdir: dir)
    end

    class Rp2040 < Board
      RSH = "tools/pico2w/rsh.rb"
      OVERLAY = "build_config/r2p2-picoruby-pico2_w.rb"
      OVERLAY_ORIGINAL = "build_config/r2p2-picoruby-pico2_w.upstream.rb"

      def build(lock)
        require_harness_revision!(lock.revision)
        sync_vendor(dir, lock.revision) do |task|
          rake(task.to_s, env: { "PICORUBY_REPO" => lock.source, "PICORUBY_REF" => lock.revision })
        end
        rake("rp2040:setup")
        rake("rp2040:build")
        warn "pico: この firmware は R2P2-dev-harness の build_config で作りました。project の build_config と gem は入っていません"
      end

      private

      # harness の firmware-patches は harness が固定する commit にしか当たらない。vendor を動かす前に止める
      def require_harness_revision!(revision)
        pinned = File.read(File.join(dir, "Rakefile"))[/^PICORUBY_REF\s*=.*"(\h{40})"/, 1]
        raise Error, "R2P2-dev-harness の Rakefile から PICORUBY_REF を読めません" unless pinned
        return if pinned == revision

        raise Error, "R2P2-dev-harness の firmware は PicoRuby #{pinned} 用です (pico.lock は #{revision})。\n" \
                     "pico.yml の revision を #{pinned} にして pico lock を回してください"
      end

      # harness の setup が必ず書き換える2つの file。人の変更ではない
      def generated?(vendor, path)
        path == OVERLAY_ORIGINAL ||
          (path == OVERLAY && File.read(File.join(vendor, OVERLAY)).start_with?("# generated by R2P2-dev-harness"))
      end
    end

    class Esp32 < Board
      RSH = "tools/esp32/rsh.rb"

      def build(_lock)
        rake("esp32:setup")
        rake("container:rake[esp32:build]")
        warn "pico: この firmware は R2P2-ESP32 と ESP32_PICORUBY の PicoRuby で作りました。pico.lock と project の build_config は効いていません"
      end
    end

    class Darwin < Base
      def build(lock)
        sync_vendor(dir, lock.revision) do |task|
          # setup は clone --branch なので commit を渡せない。既定の branch を取り、commit へは refresh で移る
          rake(task.to_s, env: { "PICORUBY_REPO" => lock.source, "PICORUBY_REF" => (lock.revision if task == :refresh) })
        end
        rake("macos:build", env: config)
        warn "pico: build_config/darwin.rb が無いので R2P2-darwin の既定の build_config で作りました" if config.empty?
      end

      def run(file, args)
        raise Error.new("target darwin の pico run は引数を渡せません", status: 2) unless args.empty?

        rake("macos:run", env: { **config, "APP" => existing_file(file) })
      end

      def flash = raise(Error, "target darwin の flash はまだありません")
      def console = rake("macos:run", env: { **config, "APP" => nil })

      private

      def dir
        require_mac!("R2P2-darwin は Xcode を使います")
        harness("R2P2_DARWIN", "minishibakobo/R2P2-darwin")
      end

      def config
        file = @project.path("build_config", "darwin.rb")
        File.file?(file) ? { "MRUBY_CONFIG" => file } : {}
      end

      def rake(*args, env: {}) = @shell.run("rake", *args, env: env, chdir: dir)
    end
  end
end
