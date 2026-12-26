module Pico
  # 外の道具を呼ぶ口はここだけ。単体テストはこれを差し替える
  class Shell
    # shell に渡す1語。要らない時はそのまま返す
    def self.quote(text) = text.match?(/\A[\w\/.:@%+=-]+\z/) ? text : "'#{text.gsub("'") { "'\\''" }}'"

    def run(*argv, env: {}, chdir: Dir.pwd, quiet: false)
      announce(argv, env) unless quiet
      $stdout.flush
      ok = Dir.chdir(chdir) { system(env, *argv) }
      return if ok

      status = ok.nil? ? 127 : $?.exitstatus || 1
      raise Error.new(status == 127 ? "#{argv.first} が見つかりません" : "失敗しました: #{argv.join(" ")}", status)
    end

    # PicoRuby の exec は env と chdir を受け取らない
    def exec(*argv, env: {}, chdir: Dir.pwd)
      $stdout.flush
      env.each { |key, value| value ? ENV[key] = "#{value}" : ENV.delete(key) }
      Dir.chdir(chdir)
      Kernel.exec(*argv)
    rescue SystemCallError
      raise Error.new("#{argv.first} が見つかりません", 127)
    end

    def capture(*argv, env: {}, chdir: Dir.pwd)
      out = read(argv, env, chdir, "")
      raise Error, "失敗しました: #{argv.join(" ")}" unless $?.exitstatus == 0

      out
    end

    # 失敗したら nil
    def try(*argv, env: {}, chdir: Dir.pwd)
      out = read(argv, env, chdir, " 2>/dev/null")
      out if $?.exitstatus == 0
    end

    private

    # PicoRuby の IO.popen は command を文字列でしか受け取らない
    def read(argv, env, chdir, redirect)
      assigns = env.map { |key, value| value ? "#{key}=#{quote(value)}" : "-u #{key}" }.sort
      command = (["env"] + assigns + argv.map { |arg| quote(arg) }).join(" ")
      IO.popen("cd #{quote(chdir)} && #{command}#{redirect}") { |io| io.read }.to_s
    end

    def quote(text) = Shell.quote(text)

    def announce(argv, env)
      shown = env.select { |_, value| value }.map { |key, value| "#{key}=#{value}" }
      $stderr.puts "pico: #{(shown + argv).join(" ")}"
    end
  end
end
