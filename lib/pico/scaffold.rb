module Pico
  class Scaffold
    TEMPLATES = File.expand_path("../../templates", __dir__)
    # template のままの名前だと、この repo 自身に効いてしまう
    DOTFILES = { "gitignore" => ".gitignore", "ruby-version" => ".ruby-version" }

    def initialize(name, parent)
      unless name.match?(/\A[a-z][a-z0-9_]*\z/)
        raise Error.new("名前は英小文字で始め、英小文字・数字・_ だけにします: #{name}", 2)
      end
      @name = name
      @class_name = name.split("_").map { |word| word.capitalize }.join
      @dir = File.join(parent, name)
    end

    def create
      raise Error, "#{@dir} は既にあります" if File.exist?(@dir)

      Dir.mkdir(@dir)
      Dir[File.join(TEMPLATES, "**", "*")].select { |file| File.file?(file) }.sort.map do |file|
        relative = fill(file.delete_prefix("#{TEMPLATES}/"))
        relative = DOTFILES.fetch(relative, relative)
        destination = File.join(@dir, relative)
        parent = File.dirname(destination)
        Dir.mkdir(parent) unless File.directory?(parent)
        File.write(destination, fill(File.read(file)))
        relative
      end
    end

    private

    def fill(text) = text.gsub("__name__", @name).gsub("__Name__", @class_name)
  end
end
