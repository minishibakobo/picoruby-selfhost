---
name: picoruby-verify
description: >-
  picoruby-selfhost (pico)、picorake、R2P2-dev-harness の ESP32 QEMU を変えて、確かめ、push・PR・報告する時の手順。
  host・wasm・ESP32 (QEMU) の3つの VM でテストを回す時、commit や push の前、PR の本文や結果の報告を書く時、
  PicoRuby・picorake・firmware の版を上げる時、「互換性ある？」「全部通った？」「もうばっちり？」と聞かれた時、
  Claude Code Web の環境の setup を変える時に使う。
---

# picoruby-verify: 確かめて、取り違えずに報告する

機械で止められる物は、下の道具が止める。道具で止められない判断だけを、その後に書く。

## 1. 道具を使う

| いつ | 何を | 止まる物 |
|---|---|---|
| pico を commit・push する前 | `R2P2_DEV_HARNESS=<path> sh test/verify.sh` | host、CRuby の無い PATH での通し、wasm、ESP32 のどれかが落ちたか、飛ばした |
| pico を push する時 | `.githooks/pre-push` (自動) | 単体テストが落ちた、commit していない変更が残っている |
| picorake を push する時 | `.githooks/pre-push` (自動。`bin/test` と `bin/compat`) | テストが落ちた、remote にある版のテストが今のコードで落ちる |
| harness の QEMU の版か build を変えた | `rake esp32:qemu:setup esp32:qemu:check esp32:qemu:pack` | 作り直しを忘れると `ruby tools/esp32/qemu_board_test.rb` が落ちる |
| cloud の setup を変えた | `tools/cloud/setup.sh` の最後に出る秒数 | 240 秒を超えると WARNING。約5分を超えると環境がキャッシュされず、session ごとに毎回回る |

- `verify.sh` が落ちるか飛ばしたら、直すまで commit しない。C 拡張と `Gemfile` に触れたら `sh test/e2e.sh full` も回す
- 文書だけの変更では回さない。その変更が通らない検査は、何も確かめない

## 2. 報告と PR に書く

- **結果は `verify.sh` の表をそのまま貼る。** 数や「0 failures」を記憶や予定で書かない。表の1行目の commit が、出す commit と同じことを見る
- **確かめていない物は、名前を挙げて書く。** macOS、実機、変更の後に回し直していない検査。QEMU で通っても「実機で動いた」とは書かない
- **落ちた後に通った時は、落ちたことも書く。** 原因が分かっていなければ、分かっていないと書く
- 「互換性はあるか」には、`bin/compat` の結果に加えて、テストに無い差 (読む file が増えた、別の class に頼り始めた、message が変わった) を差分から探して答える

## 3. テストが落ちた時、直す前に疑う物

1. **自分の足場。** 「CRuby の無い PATH」を手で作らない。`test/e2e.sh` が作る物を使う (`command -v printf` は path を返さず、壊れた link になる)
2. **同時に走らせたこと。** 一時 file の名前が秒だけの物は衝突する。名前には `Time.now.usec` を足す (mruby/c に `rand` は無い)
3. **「いつもの失敗」。** 見逃す習慣が付くと、本物の失敗も見逃す。原因を調べて、テストか実装を直す
4. **落ちた理由を捨てていないか。** `| tail` や `>/dev/null` で切らず、`tmp/work/` に全部残してから読む。捨てると、再現しない失敗の原因は二度と分からない

逆に、壊したのに通ったら、それはテストの穴。塞いでから先へ進む。

## 4. file をまとめて書き換える時

- 置き換える元の文字列が、ちょうど1か所にあることを確かめてから換える。無いか2つあれば止める
- 換えた後に、その前後を読む。箇条書きの続きの行が、隣の項目に入ることがある
- 日本語を含む file を CRuby で読む時は `LC_ALL=C.UTF-8` を付ける。無いと US-ASCII で読んで落ちる

## 5. 版を上げる時に揃える物

| 上げる物 | 揃える所 |
|---|---|
| PicoRuby | pico の `templates/pico.yml`・`templates/pico.lock`・`templates/ruby-version`・`pico.yml`・`pico.lock`・`.ruby-version`・`exe/pico`・`ruby-build/`、harness の `picoruby.lock` (その後 pack。`pico.lock` と同じ commit にする)、picorake の `bin/picoruby-vm` |
| picorake | pico の2つの `pico.lock` と README の例。picorake は先に main へ、squash せずに入れる (`pico.lock` が commit を指すため) |
| plugin | plugin の repo を先に main へ、squash せずに入れてから `pico lock <名前>` |

pico の中の食い違いは単体テストが見つける。repo をまたぐ物は `--vm esp32` が firmware との違いで止まる。

PicoRuby は最新の release に合わせる。pico が使う tarball と npm の wasm は、release にしか無い。

## 6. VM ごとの違い

- **ESP32:** `File.join`、`File.delete`、`Dir[]` が無い。`Dir.glob` は今いる directory しか見ない。`Dir.open` と `File.unlink` を使う
- **wasm:** `File::Stat` が無い。外の command は起動できない
- **mruby/c:** `new` で作り直しても、前の instance 変数が見えることがある。始めに `nil` を入れる
- **`pico` という名前:** macOS の `/usr/bin/pico` と nano は同じ名前の editor。script から呼ぶ時は path で呼ぶ
- **Release や tag:** Claude Code Web の session からは tag を push できない (403)
