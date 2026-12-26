require "yaml"

module Pico
  class Project
    TARGETS = %w[host rp2040 esp32 darwin]
    COMMANDS = %w[new run test rake console build lock flash help]

    attr_reader :root, :target, :version, :plugins

    def self.find(dir)
      root = root_of(dir)
      raise Error, "pico.yml がありません。pico new NAME で作った project の中で実行してください" if root.nil?

      new(root)
    end

    # pico.yml のある directory。無ければ nil
    def self.root_of(dir)
      root = File.expand_path(dir)
      until File.file?(File.join(root, "pico.yml"))
        parent = File.dirname(root)
        return if parent == root

        root = parent
      end
      root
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
      @plugins = plugin_sources(settings["plugins"] || {})
    end

    def path(*parts) = File.join(@root, *parts)
    def lock_path = path("pico.lock")
    def build_config = path("build_config", "host.rb")
    def build_config? = File.file?(build_config)
    def gemfile? = File.file?(path("Gemfile"))

    # project の .rb を require できるようにする場所
    def load_path(*names) = names.map { |name| path(name) }.select { |dir| File.directory?(dir) }

    private

    # サブコマンドの名前 => git の取得元。GitHub の owner/repo は短く書ける
    def plugin_sources(plugins)
      raise Error, "pico.yml の plugins は「名前: owner/repo」の形で書きます" unless plugins.is_a?(Hash)

      plugins.map do |name, source|
        raise Error, "plugin の名前は英小文字で始め、英小文字・数字・- だけにします: #{name}" unless name.to_s.match?(/\A[a-z][a-z0-9-]*\z/)
        raise Error, "#{name} は pico に組み込みのコマンドなので、plugin の名前に使えません" if COMMANDS.include?(name)

        [name, source.to_s.match?(/\A[\w.-]+\/[\w.-]+\z/) ? "https://github.com/#{source}.git" : source.to_s]
      end.to_h
    end
  end
end
