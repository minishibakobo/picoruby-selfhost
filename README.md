# picoruby-selfhost

PicoRubyをローカル（セルフホスト）で使う道具箱の入口です。コマンドは `pico`。

ビルド、実行、テスト、焼き込みの道具は、それぞれ別のrepoに既にあります。`pico` はprojectの雛形とロックファイルを持ち、残りをその道具に渡します。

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
pico build
pico run main.rb
```

| コマンド | すること |
|---|---|
| `pico new NAME` | projectを作る。名前は英小文字で始め、英小文字・数字・`_` だけ |
| `pico test [FILTER] [-j N]` | ホストのVMでテストを並列に回す。targetがどれでもホストで回る |
| `pico build` | targetに向けてbuildする |
| `pico run FILE [ARGS]` | targetで動かす。rp2040とesp32は `FILE [秒数]` |
| `pico flash` | 板に焼く |
| `pico console` | targetのshellを開く |
| `pico rake [ARGS]` | projectの `Rakefile` をpicorakeで回す（先に `pico test` でVMを作る） |
| `pico lock` | `pico.lock` を書き直す |

終了コードは委譲先のものをそのまま返します。`pico` 自身のエラーは1、使い方の間違いは2です。

## 設定とロック

`pico.yml` は手で書きます。

```yaml
name: blink
target: host        # host / rp2040 / esp32 / darwin
picoruby:
  source: https://github.com/picoruby/picoruby.git
  revision: 9ac66c5331ae190e65ebe9051c4c80fd7b3fc84a   # commit (40桁)、tag、branch
```

使うmrbgemは `build_config/host.rb` に書きます。GitHubから取るgemは `checksum_hash:` でcommitを固定します。

`pico.lock` は `pico lock` だけが書き、commitします。PicoRubyと、GitHubから取ったgemの、取得元とcommitが入ります。取得したものは `.pico/`（gitignore済み）に置きます。submoduleは使いません。

- `pico test` と、target hostの `pico build` は、取得したものとbuildに使ったものがロックと一致するかを確かめ、違えば止まります。`pico.yml` のPicoRubyや `build_config/host.rb` のgemを変えたら `pico lock` を回します。
- gitのcommitは中身のハッシュなので、チェックサムとして使います。加えて、取得したtreeに変更が無いことも確かめます。
- `pico.yml` にbranchを書いても、先へ進むのは `pico lock` を回した時だけです。

## ホストのVMは2つある

| VM | 作る道具 | PicoRubyのcommit | 使うコマンド |
|---|---|---|---|
| CRuby互換のVM | picoruby-bundler | pluginが固定する。pluginの版は `Gemfile` の `ref:` | `pico run` |
| projectのVM | `pico`（`build_config/host.rb`） | `pico.lock` | `pico test`、`pico rake` |

picoruby-bundlerのVMにはpicotestが入っておらず、projectのVMではpicoruby-bundlerが動かないので、1つにまとめていません。`pico new` の初期値は両方とも同じcommitです。ずれた時は `pico build` が知らせます。

## targetごとの対応

rp2040、esp32、darwinにはmacOSが要ります。道具のcheckoutの場所を環境変数で渡します。

| target | 環境変数 | 渡す先 |
|---|---|---|
| rp2040、esp32 | `R2P2_DEV_HARNESS` | [R2P2-dev-harness](https://github.com/minishibakobo/R2P2-dev-harness)（先にその中で `bundle install`） |
| darwin | `R2P2_DARWIN` | [R2P2-darwin](https://github.com/minishibakobo/R2P2-darwin) |

| | host | rp2040 | esp32 | darwin |
|---|---|---|---|---|
| `build` | ○ | △ | △ | △ |
| `run` | ○ | ○ | ○ | ○（引数は渡せない） |
| `flash` | − | ○ | ○ | 未対応 |
| `console` | 未対応 | 未対応 | 未対応 | ○ |

△の中身:

- **rp2040**: firmwareはR2P2-dev-harnessのbuild_configで作ります。projectの `build_config` とgemはfirmwareに入りません。アプリは `pico run` でfileとして送ります。
  PicoRubyは、R2P2-dev-harnessの `Rakefile` の `PICORUBY_REF` と同じcommitに限ります（harnessのpatchがそのcommit用のため）。`pico new` の初期値とは違うので、`pico.yml` の `revision` を書き換えて `pico lock` を回します。違うままの `pico build` は、何も動かさずに止まります。
- **esp32**: PicoRubyは `ESP32_PICORUBY` で渡したtreeを使うので、`pico.lock` は効きません。projectの `build_config` とgemも入りません。
- **darwin**: macOSのホスト向けだけです（iOSとwatchOSはR2P2-darwinを直接使います）。`build_config/darwin.rb` を置くとそれを使い、無ければR2P2-darwinの既定を使います。

rp2040とdarwinの `pico build` は、道具の `vendor/picoruby` を `pico.lock` のcommitに合わせます。そこに手を入れた変更があれば、消さずに止まります。

rp2040、esp32、darwinへの委譲は、呼び出すコマンドを単体テストで、`vendor/picoruby` を合わせる所をLinuxで確かめました。firmwareのbuild、Macでの実行、実機はまだ動かしていません。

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
