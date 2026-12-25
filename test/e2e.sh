#!/bin/sh
# 使い始めから通しで動かす。CRuby の無い PATH で回す
#   sh test/e2e.sh         pico new から pico test、console、lock まで
#   sh test/e2e.sh full    CRuby が要る所も (build_config/host.rb と Gemfile。10分ほどかかる)
set -eu
root=$(cd "$(dirname "$0")/.." && pwd -P)
everything=$PATH
tmp=$(cd "$(mktemp -d)" && pwd -P)
trap 'PATH=$everything; rm -rf "$tmp"' EXIT
export LC_ALL=C.UTF-8

fail() { echo "NG: $*" >&2; cat "$tmp/out" >&2; exit 1; }

# expect 終了コード 出力に含まれる文字列 command...
expect() {
  status=$1 text=$2
  shift 2
  code=0
  "$@" >"$tmp/out" 2>&1 </dev/null || code=$?
  [ "$code" = "$status" ] || fail "$* が $code で終わった ($status のはず)"
  grep -qF -- "$text" "$tmp/out" || fail "$* の出力に「$text」が無い"
  echo "ok: $*"
}


if [ -z "${PICORUBY:-}" ]; then
  PICORUBY=$(command -v picoruby) || { echo "PICORUBY に picoruby の場所を入れてください" >&2; exit 1; }
  export PICORUBY
fi
mkdir "$tmp/bin"
for tool in sh env git chmod basename sed dirname readlink mktemp mkdir rm cat cp grep uname; do
  ln -s "$(command -v $tool)" "$tmp/bin/$tool"
done
# PATH の pico は、同じ名前の editor (macOS の /usr/bin/pico、nano) のつもり
printf '#!/bin/sh\necho editor\nexit 9\n' >"$tmp/bin/pico"
chmod +x "$tmp/bin/pico"
pico() { "$root/exe/pico" "$@"; }
PATH=$tmp/bin
for tool in ruby rake bundle; do ! command -v $tool || { echo "CRuby が PATH に残っています" >&2; exit 1; }; done

cd "$tmp"
expect 0 "blink_led/pico.yml" pico new blink_led
cd blink_led
expect 0 "hello from blink_led" pico run main.rb
expect 0 "Total: success: 1, failure: 0" pico test
expect 0 "picorake test" pico rake -T
expect 0 "Total: success: 1, failure: 0" pico rake
expect 1 "picorake aborted!" pico rake nosuch
sed 's/hello from/bye from/' mrblib/blink_led.rb >"$tmp/broken" && cp "$tmp/broken" mrblib/blink_led.rb
expect 1 "failure: 1" pico test
cp pico.lock "$tmp/lock"
expect 0 "pico.lock" pico lock
[ "$(cat pico.lock)" = "$(cat "$tmp/lock")" ] || fail "pico lock で pico.lock が変わった"
expect 0 "build するものはありません" pico build
echo 'puts require("blink_led"), IRB::VERSION, BlinkLed.new.message' >"$tmp/irb"
pico console <"$tmp/irb" >"$tmp/out" 2>&1 || fail "pico console"
grep -q "^bye from blink_led" "$tmp/out" || fail "pico console で project の file を読めない"
echo "ok: pico console"

[ "${1:-}" = full ] || exit 0
PATH=$tmp/bin:$everything

# C 拡張の mrbgem を足した VM
mkdir build_config
cat >build_config/host.rb <<'RUBY'
load File.join(MRUBY_ROOT, "build_config", "default.rb")
MRuby.targets["host"].instance_eval do
  gem github: "minishibakobo/picorake", path: "mrbgems/picorake-spawn", checksum_hash: "21e7c7f01de2db9c3f707f487d7ee2797638c404"
end
RUBY
echo 'p Picorake::Spawn' >spawn.rb
expect 1 "pico build" pico run spawn.rb
expect 1 "picorake: https://github.com/minishibakobo/picorake.git " pico build
expect 0 "pico.lock" pico lock
grep -q "21e7c7f01de2db9c3f707f487d7ee2797638c404" pico.lock || fail "pico.lock に gem が無い"
expect 0 "" pico build
expect 0 "Picorake::Spawn" pico run spawn.rb
expect 1 "failure: 1" pico test

# Gemfile の gem を使う
rm -r build_config
cat >Gemfile <<'RUBY'
source "https://rubygems.org"

plugin "bundler-picoruby", git: "https://github.com/minishibakobo/picoruby-bundler", ref: "40d1c6ca500a175a49d01ad30d2e22f0b44d42a1"
gem "rainbow"
RUBY
echo 'require "rainbow"; puts Rainbow("x").red.inspect, ARGV.inspect' >gem.rb
expect 0 "" pico build
expect 0 '["a b"]' pico run gem.rb "a b"
