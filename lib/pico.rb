# pico は PicoRuby で動く。CRuby の標準ライブラリ (open3, fileutils, optparse など) は無い
module Pico
  class Error < StandardError
    attr_reader :status

    def initialize(message, status = 1)
      super(message)
      @status = status
    end
  end
end

require_relative "pico/shell"
require_relative "pico/project"
require_relative "pico/lock"
require_relative "pico/checkout"
require_relative "pico/vm"
require_relative "pico/cruby"
require_relative "pico/wasm"
require_relative "pico/other_vm"
require_relative "pico/host_build"
require_relative "pico/targets"
require_relative "pico/scaffold"
require_relative "pico/cli"
