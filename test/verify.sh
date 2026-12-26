#!/bin/sh
# 使える VM の全部でテストを回し、結果の表を出す。1つでも落ちるか、飛ばした物があれば0以外で終わる。
#   sh test/verify.sh         commit や push の前に。ESP32 には R2P2_DEV_HARNESS が要る
# PR や報告には、この表をそのまま貼る (数を手で書かない)
root=$(cd "$(dirname "$0")/.." && pwd -P)
log=$(mktemp -d)
status=0
rows=

# step 名前 command...
step() {
  name=$1
  shift
  begin=$(date +%s)
  if "$@" >"$log/out" 2>&1; then result=成功; else
    result="失敗 ($?)"
    status=1
    cat "$log/out"
  fi
  detail=$(grep -ao 'Total: .*' "$log/out" | tail -1)
  rows="$rows| $name | $result | ${detail:--} | $(($(date +%s) - begin))秒 |
"
}
skip() {
  rows="$rows| $1 | 飛ばした | $2 | - |
"
  status=1
}

cd "$root" || exit 1
step "単体 (host)" ./exe/pico test
step "通し (CRuby の無い PATH)" sh test/e2e.sh
cd "$log" && "$root/exe/pico" new blink >/dev/null && cd blink || exit 1
if command -v node >/dev/null; then step "雛形のテスト (wasm)" "$root/exe/pico" test --vm wasm; else skip "雛形のテスト (wasm)" "node が無い"; fi
if [ -n "${R2P2_DEV_HARNESS:-}" ]; then step "雛形のテスト (ESP32 の QEMU)" "$root/exe/pico" test --vm esp32; else skip "雛形のテスト (ESP32 の QEMU)" "R2P2_DEV_HARNESS が無い"; fi
cd / && rm -rf "$log"

echo "$(git -C "$root" rev-parse --short HEAD)$(git -C "$root" diff --quiet HEAD || echo ' + 未 commit の変更')"
printf '| 対象 | 結果 | 内訳 | 時間 |\n|---|---|---|---|\n%s' "$rows"
exit $status
