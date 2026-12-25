require "open3"

module Pico
  # 外の道具を呼ぶ口はここだけ。単体テストはこれを差し替える
  class Shell
    def run(*argv, env: {}, chdir: Dir.pwd)
      announce(argv, env)
      ok = unbundled { system(env, *argv, chdir: chdir) }
      return if ok

      raise Error.new("#{argv.first} が見つかりません", status: 127) if ok.nil?
      raise Error.new("失敗しました: #{argv.join(" ")}", status: $?.exitstatus || 1)
    end

    def exec(*argv, env: {}, chdir: Dir.pwd)
      announce(argv, env)
      unbundled { Kernel.exec(env, *argv, chdir: chdir) }
    rescue Errno::ENOENT
      raise Error.new("#{argv.first} が見つかりません", status: 127)
    end

    def capture(*argv, chdir: Dir.pwd)
      out, err, status = unbundled { Open3.capture3(*argv, chdir: chdir) }
      return out if status.success?

      raise Error, "失敗しました: #{argv.join(" ")}\n#{err}"
    rescue Errno::ENOENT
      raise Error.new("#{argv.first} が見つかりません", status: 127)
    end

    private

    def announce(argv, env)
      $stderr.puts "pico: #{(env.compact.map { |key, value| "#{key}=#{value}" } + argv).join(" ")}"
    end

    # bundle exec pico で始めても、委譲先は自分の Gemfile で動かす。
    # Bundler は起動時の ENV へ丸ごと戻すので、pico が決めた locale は入れ直す
    def unbundled
      return yield unless defined?(Bundler)

      locale = ENV["LC_ALL"]
      Bundler.with_unbundled_env do
        ENV["LC_ALL"] = locale if locale
        yield
      end
    end
  end
end
