require "base64"
require "digest"
require "json"

module Pico
  # --vm wasm: npm にある PicoRuby.wasm を Node.js で動かす
  class Wasm
    PACKAGE = "https://registry.npmjs.org/@picoruby/wasm-wasi"
    RUNNER = File.expand_path("wasm.mjs", __dir__)

    # pico.lock に書く中身。npm に無い版なら nil
    def self.entry(version, shell)
      lines = shell.capture("curl", "-sSL", "-w", "\n%{http_code}", "#{PACKAGE}/#{version}").lines
      status = lines.pop.to_s.strip
      return if status == "404"
      raise Error, "#{PACKAGE}/#{version} を読めません (HTTP #{status})" unless status == "200"

      dist = JSON.parse(lines.join)["dist"]
      { "version" => version, "source" => dist["tarball"], "integrity" => dist["integrity"] }
    end

    def initialize(project, shell)
      @project = project
      @shell = shell
    end

    def jobs(nproc) = nproc

    def command(lock)
      raise Error.new("--vm wasm には Node.js が要ります", 127) if @shell.try("node", "--version").nil?

      [["node", RUNNER], { "PICORUBY_WASM" => fetch(lock) }]
    end

    # 展開した物の場所を返す。中身を確かめ終わった物だけに印 (integrity) を付ける
    def fetch(lock)
      entry = lock.wasm
      raise Error, "pico.lock に wasm がありません。pico lock を回してください" if entry.nil?

      dir = @project.path(".pico", "wasm")
      dist = File.join(dir, "package", "dist")
      stamp = File.join(dir, "integrity")
      return dist if File.file?(stamp) && File.read(stamp) == entry["integrity"]

      archive = File.join(dir, "package.tgz")
      File.delete(stamp) if File.file?(stamp)
      @shell.run("mkdir", "-p", dir, quiet: true)
      @shell.run("curl", "-fsSL", "-o", archive, entry["source"])
      actual = "sha512-#{Base64.strict_encode64(Digest::SHA512.digest(File.binread(archive)))}"
      unless actual == entry["integrity"]
        raise Error, "#{entry["source"]} のチェックサムが pico.lock と違います\n  取得した物: #{actual}\n  pico.lock: #{entry["integrity"]}"
      end
      @shell.run("tar", "-xzf", archive, "-C", dir, quiet: true)
      unless File.binread(File.join(dist, "picoruby.wasm")).include?("revision #{lock.revision[0, 8]}")
        raise Error, "#{entry["source"]} は pico.lock の commit (#{lock.revision[0, 8]}) から作った物ではありません"
      end
      File.write(stamp, entry["integrity"])
      dist
    end
  end
end
