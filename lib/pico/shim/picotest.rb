# picotest は VM に組み込む前提で、PicoRuby では require しても残りの file を読まない。ここで全部読む。
# ESP32 でも走るので、File.join と Dir[] は使わない
picotest = ENV["PICO_PICOTEST"]
load "#{picotest}/picotest.rb"
names = []
Dir.open("#{picotest}/picotest") { |dir| dir.each { |name| names << name if name.end_with?(".rb") } }
names.sort.each { |name| load "#{picotest}/picotest/#{name}" }

# picotest が作る script は LoadError を握り潰す。test の中の require の失敗が成功に見えるので、元に戻す
module Kernel
  alias require require_original if method_defined?(:require_original) || private_method_defined?(:require_original)
end
