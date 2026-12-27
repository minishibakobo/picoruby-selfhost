require "yaml"

module Pico
  # pico.lock の中身。gems は repo 名、plugins はサブコマンドの名前 => { "source", "revision" }。
  # wasm は npm の package で、その PicoRuby の版が npm に無ければ nil
  class Lock
    HEADER = "# pico lock が書く。手で編集しない\n"
    DEFAULT = File.expand_path("../../templates/pico.lock", __dir__)

    attr_reader :picoruby, :gems, :wasm, :plugins

    def self.load(path)
      raise Error, "pico.lock がありません。pico lock で作ってください" unless File.file?(path)

      data = YAML.load(File.read(path))
      unless data.is_a?(Hash) && data["picoruby"].is_a?(Hash) && data["gems"].is_a?(Hash)
        raise Error, "pico.lock の形が違います。pico lock で作り直してください"
      end
      new(data["picoruby"], data["gems"], data["wasm"], data["plugins"] || {})
    end

    # 新しい project に入る、pico が動作を確かめた版
    def self.default = load(DEFAULT)

    def initialize(picoruby, gems, wasm = nil, plugins = {})
      @picoruby = picoruby
      @gems = gems.sort.to_h
      @wasm = wasm
      @plugins = plugins.sort.to_h
    end

    def version = @picoruby["version"]
    def source = @picoruby["source"]
    # 数字だけの commit を YAML は整数として読む
    def revision = @picoruby["revision"].to_s

    def dump
      HEADER + YAML.dump({ "picoruby" => @picoruby, "wasm" => @wasm, "gems" => @gems, "plugins" => (@plugins unless @plugins.empty?) }.compact).delete_prefix("---\n")
    end

    def differences(gems)
      (@gems.keys | gems.keys).reject { |name| @gems[name] == gems[name] }.map do |name|
        "#{name}: #{describe(@gems[name])} -> #{describe(gems[name])}"
      end
    end

    # built は build が使った gem。pico の道具 (picorake など) は VM に入らないので、記録した版をそのまま使う
    def build_differences(built) = differences(@gems.slice(*Lock.default.gems.keys).merge(built))

    private

    def describe(entry) = entry ? "#{entry["source"]} #{entry["revision"]}" : "無し"
  end
end
