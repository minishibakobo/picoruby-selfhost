require "yaml"

module Pico
  class Project
    TARGETS = %w[host rp2040 esp32 darwin]

    attr_reader :root, :target, :version

    def self.find(dir)
      root = File.expand_path(dir)
      until File.file?(File.join(root, "pico.yml"))
        parent = File.dirname(root)
        raise Error, "pico.yml がありません。pico new NAME で作った project の中で実行してください" if parent == root

        root = parent
      end
      new(root)
    end

    def initialize(root)
      @root = root
      settings = YAML.load(File.read(path("pico.yml")))
      settings = {} unless settings.is_a?(Hash)
      @target = settings["target"]
      @version = settings["picoruby"]
      raise Error, "pico.yml の target は #{TARGETS.join(" / ")} のどれかです: #{@target.inspect}" unless TARGETS.include?(@target)
      # 4.1 と書くと YAML は小数として読む
      unless @version.is_a?(String) && @version.match?(/\A\d+\.\d+\.\d+\z/)
        raise Error, "pico.yml の picoruby は 4.1.0 のように3つの数字で書きます: #{@version.inspect}"
      end
    end

    def path(*parts) = File.join(@root, *parts)
    def lock_path = path("pico.lock")
    def build_config = path("build_config", "host.rb")
    def build_config? = File.file?(build_config)
    def gemfile? = File.file?(path("Gemfile"))

    # project の .rb を require できるようにする場所
    def load_path(*names) = names.map { |name| path(name) }.select { |dir| File.directory?(dir) }
  end
end
