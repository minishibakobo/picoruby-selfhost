# locale が無い環境だと Ruby は US-ASCII で読み、PicoRuby の build が日本語を含む mrbgem.rake で落ちる。
# 子プロセスにも効かせるので ENV に入れる
unless [ENV["LC_ALL"], ENV["LC_CTYPE"], ENV["LANG"]].compact.find { |value| !value.empty? }.to_s.match?(/utf-?8/i)
  ENV["LC_ALL"] = "C.UTF-8"
  Encoding.default_external = Encoding::UTF_8
end

module Pico
  class Error < StandardError
    attr_reader :status

    def initialize(message, status: 1)
      super(message)
      @status = status
    end
  end
end

require_relative "pico/version"
require_relative "pico/shell"
require_relative "pico/project"
require_relative "pico/lock"
require_relative "pico/checkout"
require_relative "pico/targets"
require_relative "pico/scaffold"
require_relative "pico/cli"
