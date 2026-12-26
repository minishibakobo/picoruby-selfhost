# picoruby-selfhost

PicoRubyを入れたら、あとは `pico` だけ。CRubyなしで、作る・動かす・テストする。同じテストが、手元でもwasmでもESP32（QEMU）でも走ります。

`pico` は、PicoRuby版の `cargo` のようなコマンドです。projectの雛形、実行、テスト、版の固定を1つで受け持ちます。

- **`pico` 自身もPicoRubyで動く。** CRubyが要るのは、PicoRubyを入れる時と、下の「CRubyが要る時」にある場合だけです。
- **同じテストを3つのPicoRubyで回せる。** `pico test` は自分のマシン、`--vm wasm` はNode.js、`--vm esp32` はQEMUのESP32-S3で動かします。
- **どのPicoRubyで動くかをprojectが覚えている。** `pico.lock` にcommitを記録し、違うPicoRubyで動かそうとすると止まります。

どのprojectでも同じ操作は `pico`、そのprojectだけの手順は `Rakefile` に書いて `pico rake` で動かします。`rails` コマンドと `rake` の使い分けと同じです。書き方は `rake` と同じで、使える範囲は[picorake](https://github.com/minishibakobo/picorake)にあります。

```sh
pico new blink     # 作る
pico run main.rb   # 動かす
pico test          # テストする
pico rake hi       # Rakefileに書いたtaskを動かす
```

テストの実行はpicotest、taskはpicorake、`Gemfile` のgemはpicoruby-bundler、板への書き込みはR2P2-dev-harnessに任せます。`pico` は、それらを正しい版で揃えて呼び出す入口です。

## 入れる

PicoRuby 4.1.0とgitが要ります。PicoRubyはrbenvで入れます。

```sh
git clone https://github.com/minishibakobo/picoruby-selfhost
cd picoruby-selfhost
RUBY_BUILD_DEFINITIONS="$PWD/ruby-build" rbenv install picoruby-4.1.0
ln -s "$PWD/exe/pico" ~/.local/bin/pico    # PATHの通った場所ならどこでもよい
```

`rbenv install` はPicoRubyをソースからbuildするので、CRubyとCコンパイラとOpenSSLが要り、数分かかります。ruby-buildにpicoruby-4.1.0が入った後は、`RUBY_BUILD_DEFINITIONS=` は要りません。

macOSの `/usr/bin/pico` やnanoの `pico` は、同じ名前の別のコマンド（エディタ）です。`command -v pico` が上のlinkを指すように、置いた場所をPATHの `/usr/bin` より前にします。

`pico` が使うPicoRubyは、環境変数 `PICORUBY`、rbenvの `picoruby-<版>`、PATHの `picoruby` の順に探します。

## 使う

```sh
pico new blink
cd blink
pico run main.rb   # hello from blink
pico test
```

| コマンド | すること |
|---|---|
| `pico new NAME` | projectを作る。名前は英小文字で始め、英小文字・数字・`_` だけ |
| `pico run FILE [ARGS]` | 動かす。`mrblib/` のfileを `require` できる |
| `pico test [FILTER] [-j N]` | `test/` のpicotestを並列に回す。初回だけpicotestを取得する |
| `pico rake [ARGS]` | projectの `Rakefile` を[picorake](https://github.com/minishibakobo/picorake)で回す。初回だけpicorakeを取得する |
| `pico console` | picoirb（本家のIRB）を開く。`mrblib/` のfileを `require` できる |
| `pico lock [PLUGIN]` | `pico.lock` を書き直す。`PLUGIN` を付けると、そのpluginを最新のcommitにする |
| `pico build` | `build_config/host.rb` や `Gemfile` を足したprojectでだけ使う |

終了コードは動かしたものをそのまま返します。`pico` 自身のエラーは1、使い方の間違いは2、要る道具が無い時は127です。

## 設定とロック

`pico.yml` は手で書きます。

```yaml
name: blink
target: host        # host / rp2040 / esp32 / darwin
picoruby: 4.1.0
```

`pico.lock` は `pico lock` だけが書き、commitします。PicoRubyの版とcommit、`pico test` と `pico rake` が使うpicoruby-picotest-parallelとpicorakeのcommit、`--vm wasm` が使うPicoRuby.wasmのチェックサムが入ります。

- `pico run`、`pico test`、`pico rake`、`pico console` は、動いているPicoRubyが `pico.lock` の版とcommitでなければ止まります。
- `pico test` は、picotestをPicoRubyのrepoの同じcommitから取ります。取得したものは `.pico/`（gitignore済み）に置き、submoduleは使いません。
- gitのcommitは中身のハッシュなので、チェックサムとして使います。取得したtreeに変更が無いことも毎回確かめます。
- PicoRubyの版を変える時は、`pico.yml` と `.ruby-version` を書き換えて `pico lock` を回します。

## ほかのVMでテストする

`--vm` を付けると、同じテストやscriptをwasmやESP32のPicoRubyで動かします。`pico.yml` の `target` は変えません。

```sh
pico test --vm wasm
pico run --vm esp32 main.rb    # --vm はFILEの前に書く。後ろはFILEへの引数
```

| VM | 要るもの | 雛形のテストにかかる時間 |
|---|---|---|
| 付けない（自分のマシン） | 無し | 0.1秒 |
| `--vm wasm` | Node.jsとcurl | 0.6秒。初回だけnpmからPicoRuby.wasmを取る |
| `--vm esp32` | `R2P2_DEV_HARNESS` に[R2P2-dev-harness](https://github.com/minishibakobo/R2P2-dev-harness)の場所。先にその中で `rake esp32:qemu:setup`（Linux x86_64か、Apple Containerを入れたMac） | 11秒。classごとにQEMUでESP32-S3を起動する |

- テストを集めて結果をまとめるのは自分のマシンのPicoRubyで、testのclassを1つずつ、選んだVMで動かします。
- PicoRuby.wasmは `pico.lock` のチェックサムと、作られた元のcommitを確かめてから使います。ESP32は、R2P2-dev-harnessのfirmwareのPicoRubyが `pico.lock` のcommitと違えば止まります。
- どちらのVMでも `sh` や `system` は使えません。wasmから見えるfileは、動かすscriptと `mrblib/`（テストでは `lib/` と `test/` も）だけです。
- QEMUで分かるのは、ESP32のメモリとCPUでRubyの処理が通ることまでです。GPIO、BLE、USBなど、板の部品の動きは実機で確かめます。

## サブコマンドを足す

別のrepoの道具を、`pico` のサブコマンドとして使えます。`pico.yml` に名前とrepoを書き、`pico lock` を回します。

```yaml
plugins:
  spinel: minishibakobo/spinel-mrbgem    # GitHubのowner/repo。ほかのgitのURLも書ける
```

```sh
pico lock                                     # commitをpico.lockに記録する
pico spinel kernel.rb Calc.add -o calc        # 記録したcommitのspinel-mrbgemが動く
pico lock spinel                              # spinelだけを最新にする
```

動くのは、`pico.yml` に書いて `pico.lock` に記録した物だけです。`pico lock` を回しても、名指ししないpluginは進みません。取得した物は `.pico/plugins/` に置き、毎回commitと変更の有無を確かめます。

### pluginを作る

repoに、実行できる `exe/pico-<名前>` を置くだけです。`pico` のライブラリは要らず、どの言語で書いてもかまいません。

```ruby
#!/usr/bin/env ruby
load File.expand_path("../my-tool.rb", __dir__)
```

- 引数はそのまま渡り、終了コードはそのまま返ります。今いるdirectoryで動きます。
- `ruby` はCRubyです（projectの `.ruby-version` がPicoRubyを指していても）。PicoRubyで動かす物は、環境変数 `PICORUBY` のPicoRubyを使います。
- 環境変数 `PICO_ROOT` に、projectの場所が入ります。
- 名前は英小文字・数字・`-` だけで、`pico` に組み込みのコマンドと同じ名前は使えません。

## CRubyが要る時

| すること | 要る理由 |
|---|---|
| PicoRubyを入れる | PicoRubyのbuildにrakeを使う |
| C拡張のmrbgemを足す（`build_config/host.rb`） | 同上。`pico build` がprojectのVMを `.pico/` に作り、`pico run` と `pico test` がそれを使う |
| rubygems.orgのgemを使う（`Gemfile`） | Bundlerが要る。`pico build` と `pico run` を[picoruby-bundler](https://github.com/minishibakobo/picoruby-bundler)に任せる |

projectの `.ruby-version` はPicoRubyを指しますが、CRubyが要る所では `pico` が `rbenv global` のCRubyを使います。別の版にするには `PICO_CRUBY=4.0.10` のように渡します。

### C拡張のmrbgemを足す

`build_config/host.rb` に、標準の構成へ足すgemを書きます。

```ruby
load File.join(MRUBY_ROOT, "build_config", "default.rb")
MRuby.targets["host"].instance_eval do
  gem github: "minishibakobo/picorake", path: "mrbgems/picorake-spawn", checksum_hash: "cd75294c544aae040a0ce0a473ad670ec9998974"
end
```

`pico lock` を回すと、buildして、使ったgemのcommitを `pico.lock` に書きます。その後の `pico build` は、使ったgemが `pico.lock` と違えば止まります。`pico console` には足したgemは入りません。

### `Gemfile` のgemを使う

```ruby
source "https://rubygems.org"

plugin "bundler-picoruby", git: "https://github.com/minishibakobo/picoruby-bundler", ref: "40d1c6ca500a175a49d01ad30d2e22f0b44d42a1"
gem "rainbow"
```

`pico run` は、picoruby-bundlerが作る別のVMで動きます。そのPicoRubyのcommitはpluginが決めるので、`pico.lock` は効きません。`pico test` は `Gemfile` のgemを使えません。

## ほかのtarget

`pico` は板とAppleの環境にも対応しています。`pico.yml` の `target` を変えると、`build` と `run` の渡し先が変わり、`pico flash`（板に焼く）も使えます。既定は `host` で、自分のマシンで使うだけならこの節は要りません。

| target | 渡す先 | checkoutの場所を入れる環境変数 | 使えるコマンド |
|---|---|---|---|
| `rp2040`、`esp32` | [R2P2-dev-harness](https://github.com/minishibakobo/R2P2-dev-harness)（先にその中で `bundle install`） | `R2P2_DEV_HARNESS` | `build`、`run FILE [秒数]`、`flash` |
| `darwin`（macOSのみ。iOSとwatchOSは対象外） | [R2P2-darwin](https://github.com/minishibakobo/R2P2-darwin) | `R2P2_DARWIN` | `build`、`run FILE`、`console` |

どれもmacOSとCRubyが要ります。PicoRubyの版とgemは渡す先が決めるので、`pico.lock` と `mrblib/` は効きません。`pico run` は1つのfileだけを送ります。`pico test` はtargetがどれでも自分のマシンで回ります。

## 確かめた範囲

Linux (x86_64) で、上の「使う」と「ほかのVMでテストする」、「CRubyが要る時」を動かしました。macOS 27.2.1 (arm64) では、「使う」と「ほかのVMでテストする」を動かしました。macOSでの「CRubyが要る時」と、`rp2040`・`esp32`・`darwin` への受け渡しは、まだ動かしていません。

## 開発

このrepo自身が `pico` のprojectです。

```sh
./exe/pico test           # 単体テスト
sh test/e2e.sh            # CRubyの無いPATHで、pico newからpico lockまで
sh test/e2e.sh full       # CRubyが要る所まで。10分ほどかかる
sh test/verify.sh         # host、wasm、ESP32を全部回して結果の表を出す
```

`git config core.hooksPath .githooks` で、pushの前に単体テストが走り、落ちたらpushを止めます（Claude Codeでは自動で有効になります）。確かめて報告するまでの手順は `.claude/skills/picoruby-verify/` にあります。

## ライセンス

[MIT](LICENSE)
