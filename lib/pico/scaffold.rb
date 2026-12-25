require "fileutils"

module Pico
  class Scaffold
    TEMPLATES = File.expand_path("../../templates", __dir__)
    NAME = /\A[a-z][a-z0-9_]*\z/

    def initialize(name, parent)
      raise Error.new("名前は英小文字で始め、英小文字・数字・_ だけにします (#{NAME.source}): #{name}", status: 2) unless name.match?(NAME)

      @name = name
      @class_name = name.split("_").map(&:capitalize).join
      @dir = File.join(parent, name)
    end

    def create
      raise Error, "#{@dir} は既にあります" if File.exist?(@dir)

      Dir[File.join(TEMPLATES, "**", "*")].select { |file| File.file?(file) }.sort.map do |file|
        relative = fill(file.delete_prefix("#{TEMPLATES}/"))
        # template のままの名前だと、この repo 自身の .gitignore として効いてしまう
        relative = ".gitignore" if relative == "gitignore"
        destination = File.join(@dir, relative)
        FileUtils.mkdir_p(File.dirname(destination))
        File.write(destination, fill(File.read(file)))
        relative
      end
    end

    private

    def fill(text) = text.gsub("__name__", @name).gsub("__Name__", @class_name)
  end
end
