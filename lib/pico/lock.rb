require "yaml"

module Pico
  # pico.lock の中身。gems は repo 名 => { "source", "revision" }
  class Lock
    HEADER = "# pico lock が書く。手で編集しない\n"

    attr_reader :picoruby, :gems

    def self.load(path)
      raise Error, "pico.lock がありません。pico lock で作ってください" unless File.file?(path)

      data = YAML.safe_load_file(path)
      unless data.is_a?(Hash) && data["picoruby"].is_a?(Hash) && data["gems"].is_a?(Hash)
        raise Error, "pico.lock の形が違います。pico lock で作り直してください"
      end
      new(picoruby: data["picoruby"], gems: data["gems"])
    rescue Psych::Exception => e
      raise Error, "pico.lock を読めません: #{e.message}"
    end

    def initialize(picoruby:, gems:)
      @picoruby = picoruby
      @gems = gems.sort.to_h
    end

    def source = @picoruby["source"]
    def revision = @picoruby["revision"].to_s

    def dump
      HEADER + YAML.dump({ "picoruby" => @picoruby, "gems" => @gems }).delete_prefix("---\n")
    end

    def differences(other)
      mine = { "picoruby" => @picoruby, **@gems }
      theirs = { "picoruby" => other.picoruby, **other.gems }
      (mine.keys | theirs.keys).reject { |name| mine[name] == theirs[name] }.map do |name|
        "#{name}: #{describe(mine[name])} -> #{describe(theirs[name])}"
      end
    end

    private

    def describe(entry) = entry ? entry.values_at("source", "revision", "version").compact.join(" ") : "無し"
  end
end
