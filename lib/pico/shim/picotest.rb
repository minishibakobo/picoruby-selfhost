# picotest は VM に組み込む前提で、PicoRuby では require しても残りの file を読まない。ここで全部読む
load File.join(ENV["PICO_PICOTEST"], "picotest.rb")
Dir[File.join(ENV["PICO_PICOTEST"], "picotest", "*.rb")].sort.each { |file| load file }

# picotest が作る script は LoadError を握り潰す。test の中の require の失敗が成功に見えるので、元に戻す
module Kernel
  alias require require_original if method_defined?(:require_original) || private_method_defined?(:require_original)
end
