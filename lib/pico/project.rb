require "yaml"

module Pico
  class Project
    TARGETS = %w[host rp2040 esp32 darwin].freeze

    attr_reader :root, :name, :target, :source, :revision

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
      settings = YAML.safe_load_file(path("pico.yml"))
      picoruby = settings.is_a?(Hash) && settings["picoruby"]
      unless picoruby.is_a?(Hash) && settings["name"] && picoruby["source"] && picoruby["revision"]
        raise Error, "pico.yml に name と picoruby.source と picoruby.revision が要ります"
      end
      @name = settings["name"]
      @target = settings["target"]
      raise Error, "pico.yml の target は #{TARGETS.join(" / ")} のどれかです: #{@target.inspect}" unless TARGETS.include?(@target)

      @source = picoruby["source"]
      @revision = picoruby["revision"].to_s
    rescue Psych::Exception => e
      raise Error, "pico.yml を読めません: #{e.message}"
    end

    def path(*parts) = File.join(@root, *parts)
    def lock_path = path("pico.lock")
    def build_config = path("build_config", "host.rb")
    def vm = path(".pico", "picoruby", "build", "host", "bin", "picoruby")
    def picorake = path(".pico", "picoruby", "build", "host", "bin", "picorake")
  end
end
