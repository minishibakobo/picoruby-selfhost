module Pico
  # --vm で選ぶ、host 以外の VM。command は [argv の頭, 環境変数] を返す。
  # どの command も `command SCRIPT [ARGS]` で SCRIPT を動かし、その exit の値で終わる。例外で終われば0以外
  module OtherVM
    NAMES = %w[wasm esp32]

    def self.for(name, project, shell, env) = name == "wasm" ? Wasm.new(project, shell) : Esp32.new(env)

    # QEMU と firmware は R2P2-dev-harness が持つ
    class Esp32
      def initialize(env)
        @env = env
      end

      # 1つごとに ESP32 を起動するので、増やし過ぎると時間切れになる
      def jobs(nproc) = [nproc, 4].min

      def command(lock)
        dir = @env["R2P2_DEV_HARNESS"].to_s
        raise Error, "R2P2_DEV_HARNESS に minishibakobo/R2P2-dev-harness の checkout の場所を入れてください" if dir.empty?

        path = File.join(File.expand_path(dir), "tools", "esp32", "qemu_vm")
        # firmware の PicoRuby が pico.lock と違えば、qemu_vm が止まる
        return [[path], { "PICO_PICORUBY_REVISION" => lock.revision }] if File.executable?(path)

        raise Error, "#{path} がありません。R2P2-dev-harness を新しくして、その中で rake esp32:qemu:setup を回してください"
      end
    end
  end
end
