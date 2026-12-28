module Pico
  # CRuby の道具 (rake, bundle) を呼ぶ時の環境変数
  module CRuby
    # CRuby を選ぶ環境変数。CRuby があるかは見ない
    def self.select(shell, dir, env = ENV)
      result = {}
      # locale が無いと CRuby は US-ASCII で読み、PicoRuby の build が日本語を含む mrbgem.rake で落ちる
      locale = [env["LC_ALL"], env["LC_CTYPE"], env["LANG"]].find { |value| value && !value.empty? }
      result["LC_ALL"] = "C.UTF-8" unless locale.to_s.downcase.include?("utf")
      version = env["PICO_CRUBY"] || rbenv_global(shell, dir)
      result["RBENV_VERSION"] = version if version
      path = without_picoruby(env["PATH"].to_s)
      result["PATH"] = path unless path == env["PATH"].to_s
      result
    end

    def self.env(shell, dir, env = ENV)
      result = select(shell, dir, env)
      return result if shell.try("ruby", "-e", "print RUBY_ENGINE", env: result, chdir: dir) == "ruby"

      raise Error.new("ここでは CRuby が要ります。rbenv で CRuby を入れ、PICO_CRUBY に版を入れてください (例: PICO_CRUBY=4.0.10)", 127)
    end

    def self.without_picoruby(path)
      path.split(":").reject { |dir| dir.include?("/versions/picoruby-") && dir.end_with?("/bin") }.join(":")
    end

    # project の .ruby-version は PicoRuby を指すので、その間だけ rbenv global の CRuby を使う
    def self.rbenv_global(shell, dir)
      return unless shell.try("rbenv", "version-name", chdir: dir).to_s.start_with?("picoruby")

      shell.try("rbenv", "global", chdir: dir)&.lines&.first&.strip
    end
  end
end
