module Pico
  # host 以外の target への委譲。PicoRuby の版と build_config は、渡した先の repo が決める
  module Targets
    def self.for(project, shell, env: ENV, platform: RUBY_PLATFORM)
      { "rp2040" => Rp2040, "esp32" => Esp32, "darwin" => Darwin }[project.target].new(project, shell, env, platform)
    end

    class Base
      def initialize(project, shell, env, platform)
        @project = project
        @shell = shell
        @env = env
        @platform = platform
      end

      private

      def checkout(variable, repository)
        raise Error, "target #{@project.target} には macOS が要ります" unless @platform.downcase.include?("darwin")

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
    end

    class Board < Base
      def run(file, args)
        seconds = args.first || "20"
        raise Error.new("使い方: pico run FILE [SECONDS]", 2) if args.size > 1 || !seconds.match?(/\A[1-9]\d*\z/)

        path = existing_file(file)
        raise Error, "rake の引数に渡せない文字 ([ ] ,) が path にあります: #{path}" if path.match?(/[\[\],]/)

        rake("#{@project.target}:run[#{path},#{seconds}]")
      end

      def flash = rake("#{@project.target}:flash")

      def console
        raise Error, "target #{@project.target} の console はありません"
      end

      private

      # serialport は R2P2-dev-harness の Gemfile にある
      def rake(*tasks)
        dir = checkout("R2P2_DEV_HARNESS", "minishibakobo/R2P2-dev-harness")
        @shell.run("bundle", "exec", "rake", *tasks, env: CRuby.env(@shell, dir, @env), chdir: dir)
      end

      def built = $stderr.puts("pico: この firmware の PicoRuby と gem は R2P2-dev-harness が決めたものです。project の mrblib は入っていません")
    end

    class Rp2040 < Board
      def build
        rake("setup", "rp2040:setup", "rp2040:build")
        built
      end
    end

    class Esp32 < Board
      def build
        rake("esp32:setup", "container:rake[esp32:build]")
        built
      end
    end

    class Darwin < Base
      def build = rake("setup", "macos:build")

      def run(file, args)
        raise Error.new("target darwin の pico run は引数を渡せません", 2) unless args.empty?

        rake("macos:run", "APP" => existing_file(file))
      end

      def flash = raise(Error, "target darwin には焼く相手がありません")
      def console = rake("macos:run", "APP" => nil)

      private

      def rake(*tasks, **env)
        dir = checkout("R2P2_DARWIN", "minishibakobo/R2P2-darwin")
        @shell.run("rake", *tasks, env: CRuby.env(@shell, dir, @env).merge(env), chdir: dir)
      end
    end
  end
end
