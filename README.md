# picoruby-selfhost

PicoRubyを自分のマシンで動かすための道具箱の入口です。コマンドは `pico`。

projectの雛形を作り、使うPicoRubyのcommitをロックファイルで固定し、テストと実行までを1つのコマンドで回します。buildやテストの中身は、既にある道具（[picoruby-bundler](https://github.com/minishibakobo/picoruby-bundler)、[picoruby-picotest-parallel](https://github.com/minishibakobo/picoruby-picotest-parallel)、[picorake](https://github.com/minishibakobo/picorake)）に任せます。

## 入れる

CRuby 4.0以上、git、Cコンパイラ、OpenSSLが要ります。

```sh
git clone https://github.com/minishibakobo/picoruby-selfhost
cd picoruby-selfhost
rake install
```

macOSでは、OpenSSLをリンクできるように `export LIBRARY_PATH="$(brew --prefix openssl@3)/lib"` を設定します。

## 使う

```sh
pico new blink
cd blink
pico test          # 初回はPicoRubyの取得とbuildで数分かかる
pico build         # 初回は数分かかる
pico run main.rb   # hello from blink
```

| コマンド | すること |
|---|---|
| `pico new NAME` | projectを作る。名前は英小文字で始め、英小文字・数字・`_` だけ |
| `pico test [FILTER] [-j N]` | テストを並列に回す |
| `pico build` | buildする |
| `pico run FILE [ARGS]` | 動かす |
| `pico rake [ARGS]` | projectの `Rakefile` をpicorakeで回す（先に `pico test` でVMを作る） |
| `pico lock` | `pico.lock` を書き直す |

終了コードは委譲先のものをそのまま返します。`pico` 自身のエラーは1、使い方の間違いは2です。

## 設定とロック

| file | 書く人 | 中身 |
|---|---|---|
| `pico.yml` | 自分 | projectの名前、target、使うPicoRuby（commit、tag、branch） |
| `build_config/host.rb` | 自分 | 使うmrbgem。GitHubから取るgemは `checksum_hash:` でcommitを固定する |
| `pico.lock` | `pico lock` | 実際に使ったPicoRubyとmrbgemの、取得元とcommit |

3つともcommitします。取得したものは `.pico/`（gitignore済み）に置き、submoduleは使いません。

- `pico test` と `pico build` は、使ったものがロックと違えば止まります。`pico.yml` のPicoRubyや `build_config/host.rb` のgemを変えたら `pico lock` を回します。
- gitのcommitは中身のハッシュなので、チェックサムとして使います。取得したtreeに変更が無いことも確かめます。
- `pico.yml` にbranchを書いても、先へ進むのは `pico lock` を回した時だけです。

## VMは2つある

| VM | 作る道具 | PicoRubyのcommit | 使うコマンド |
|---|---|---|---|
| CRuby互換のVM | picoruby-bundler | pluginが固定する。pluginの版は `Gemfile` の `ref:` | `pico run` |
| projectのVM | `pico`（`build_config/host.rb`） | `pico.lock` | `pico test`、`pico rake` |

picoruby-bundlerのVMにはpicotestが入っておらず、projectのVMではpicoruby-bundlerが動かないので、1つにまとめていません。`pico new` の初期値は両方とも同じcommitです。ずれた時は `pico build` が知らせます。

## ほかのtarget

`pico` は板とAppleの環境にも対応しています。`pico.yml` の `target` を変えると、`build` と `run` の渡し先が変わり、`pico flash`（板に焼く）と `pico console`（shellを開く）も使えます。既定は `host` で、自分のマシンで使うだけならこの節は要りません。

| target | 渡す先 | checkoutの場所を入れる環境変数 | 使えるコマンド |
|---|---|---|---|
| `rp2040`、`esp32` | [R2P2-dev-harness](https://github.com/minishibakobo/R2P2-dev-harness)（先にその中で `bundle install`） | `R2P2_DEV_HARNESS` | `build`、`run FILE [秒数]`、`flash` |
| `darwin`（macOSのみ。iOSとwatchOSは対象外） | [R2P2-darwin](https://github.com/minishibakobo/R2P2-darwin) | `R2P2_DARWIN` | `build`、`run FILE`、`console` |

どれもmacOSが要ります。`pico test` はtargetがどれでも自分のマシンで回ります。Macと実機ではまだ動かしていません。

- **rp2040、esp32**: projectの `build_config` とgemはfirmwareに入りません。アプリは `pico run` で1つのfileとして送ります。
- **rp2040**: `pico.yml` の `revision` を、R2P2-dev-harnessの `Rakefile` にある `PICORUBY_REF` のcommitに書き換え、`pico lock` を回します。違うままの `pico build` は、何も動かさずに止まります。
- **esp32**: PicoRubyは `ESP32_PICORUBY` で渡したtreeを使うので、`pico.lock` は効きません。
- **darwin**: `build_config/darwin.rb` を置くとそれを使い、無ければR2P2-darwinの既定を使います。
- **rp2040、darwin**: `pico build` は、渡す先の `vendor/picoruby` を `pico.lock` のcommitに合わせます。そこに手を入れた変更があれば、消さずに止まります。

## 開発

```sh
bundle install
bundle exec rake test                       # 単体テスト。networkは不要
bundle exec rake test:e2e                   # PicoRubyを実際に取得してbuildし、pico testまで
PICO_E2E=full bundle exec rake test:e2e     # pico buildとpico runまで
```

`pico new` が書き込む初期のcommitは `templates/` の `pico.yml`、`pico.lock`、`build_config/host.rb`、`Gemfile` にあります。揃っているかは単体テストが確かめます（`Gemfile` を除く）。

## ライセンス

[MIT](LICENSE)
