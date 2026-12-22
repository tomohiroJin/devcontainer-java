# 検証記録（Issue #7 / Issue #15）

## 2026-12-22 gh を apt リポジトリに戻す

2026-12-16 に gh をソースからビルドする方式に変えた際の「apt に戻す条件」（下記「gh の HIGH 2件への対応」）が満たされたため、GitHub 公式の署名付き apt リポジトリからの導入に戻しました。関連: [Issue #15](https://github.com/tomohiroJin/devcontainer-java/issues/15)。

- 条件の確認: gh v2.108.0（2026-12-16 リリース）の `go.mod` が `golang.org/x/net` v0.64.0 を指定している。2026-12-21 の devcontainer-typescript / devcontainer-kotlin の CI が、GitHub の apt リポジトリから `gh version 2.108.0 (2026-12-16)` を導入している。
- Dockerfile: `gh-build` ステージ（digest 固定の `golang` イメージ）、`COPY --from=gh-build`、`gh completion` による補完の生成を削除。署名鍵 `.devcontainer/apt/githubcli-archive-keyring.gpg` と `.devcontainer/apt/SHA256SUMS` を PR #16 の最初のコミット（`e59f3f5`）から戻し（devcontainer-typescript の main の鍵とバイト単位で一致、SHA-256 `6084d5d7bd8e288441e0e94fc6275570895da18e6751f70f057485dc2d1a811b`）、apt のソースを追加して `gh` を他のパッケージと同じ `apt-get install` で導入する。`gh` は `/usr/bin/gh`、bash の補完はパッケージに含まれる `/usr/share/bash-completion/completions/gh`。
- 版の固定: 他の apt パッケージと同じく版は固定しない（ビルド時点の最新版）。下限の確認だけを CI に置く。
- CI: `devcontainer` ジョブで鍵の SHA-256 の照合を復活。コンテナ内の確認は、`gh --version` の版の完全一致（2.107.0）から、`dpkg --compare-versions` による **2.108.0 以上**（x/net v0.64.0 以上を含む最初のリリース）の確認に変更し、以後の gh のリリースで CI が壊れないようにした。`/usr/bin/gh` であること、補完のファイルが `gh` パッケージのものであること（`dpkg -S`）、補完を読み込むと `complete -p gh` が登録されることを確認する。Trivy の監査（HIGH / CRITICAL で失敗、除外なし）は変更していない。
- Dependabot: `golang` イメージだけのための設定はなかったため変更なし（docker の更新対象から `gh-build` ステージが消えるだけ）。
- 検証: この環境ではプロキシが `cli.github.com` を遮断し、Docker Hub もレート制限があるため、イメージはビルドしていない。ビルド・コンテナ内の確認・Trivy の監査は PR の CI（amd64 / arm64）で確認した。
- PR #17 の CI（コミット `26841ec`、run 51062787059）: amd64 / arm64 とも鍵の照合が成功し、apt から `gh` 2.108.0 を導入（`gh version 2.108.0 (2026-12-16)`）、コンテナ内の全確認が成功。Trivy 0.77.0 の検出は CRITICAL 0 / HIGH 0 / MEDIUM 139 / LOW 5 / UNKNOWN 0（312 パッケージ）。verify ジョブは Linux / Windows が成功（macOS は runner の待ちが続き、次のコミットの CI で確認）。

## 2026-12-16 Issue #15: 再監査と Live Share のホスト構成

[Issue #15](https://github.com/tomohiroJin/devcontainer-java/issues/15) の対応記録です。devcontainer-typescript（PR #23）と devcontainer-python で採用した構成のうち、このリポジトリに当てはまるものを取り込みました。調査日は 2026-12-16 です。

### 再監査と最新化

対応開始時点の main の CI（週次実行、2026-12-14）は成功していました。

| 対象 | 変更前 | 採用 | 理由・確認方法 |
| --- | --- | --- | --- |
| JDK / ベースイメージ | Temurin 25.0.5+8（`25.0.5_8-jdk-noble`） | **25.0.5.1+2**（`25.0.5.1_2-jdk-noble@sha256:0538ad255ad3893e3598b0b46f0314ae258481d483428c28f0ec3743602ac210`） | 前回（2026-11-19）未公開だった公式イメージのタグを Docker Hub の tags API で確認。index の digest は registry から取得した index 本体の SHA-256。linux/amd64 の manifest（`sha256:e23541eb…`）の JDK レイヤーを展開し、`release` が `Temurin-25.0.5.1+2`、`java -version` が `25.0.5.1 2026-11-17 LTS`、OS が Ubuntu 24.04.5 であることを確認。arm64 の manifest も同じ index に含まれる。CI の `java-version` も `25.0.5.1+2` に揃えた（setup-java v6.3.0 が JEP 322 の4桁表記を受け付けることをソースで確認） |
| Gradle | 9.9.1 | **9.9.4** | services.gradle.org の versions API で current（2026-12-10 公開）。配布 ZIP の SHA-256 `b2e9488498a2495d12f499d55c9a16fc48b1961ef051d384e13276e333de9f9b` を API の値と、実際にダウンロードした ZIP の `sha256sum` で照合。Wrapper JAR の SHA-256 は API の `wrapperChecksum` が 9.9.1 と同じ `621008af…` で、9.9.4 の `wrapper` タスクで再生成しても JAR・`gradlew`・`gradlew.bat` に差分なし（properties のみ更新） |
| Mockito | 5.24.0 | **5.25.0** | Maven Central の最新 release。推移的依存は Byte Buddy 1.17.7 → 1.18.17、Objenesis 3.3 は mockito-core 5.25.0 の POM から依存が外れたためロックから消えた（POM で確認） |
| Commons Lang / JUnit | 3.22.0 / 6.1.3 | 変更なし | Maven Central で最新 release のまま。JUnit 6.2.0-M1 はマイルストーンのため不採用 |
| Trivy | 0.76.2 | **0.77.0** | aquasecurity/trivy の最新タグ（2026-12-01）。GitHub Actions の pin（checkout v7.0.1、setup-java v6.3.0、setup-trivy v0.3.1、upload-artifact v7.0.2）は `git ls-remote --tags` で最新のまま |

依存の更新は `scripts/refresh-dependencies.sh` と同じ手順（`--write-locks --write-verification-metadata sha256` の後に `--offline clean build`）で行いました。追加された9ファイル（byte-buddy / byte-buddy-agent / byte-buddy-parent 1.18.17、mockito-core / mockito-junit-jupiter 5.25.0 の jar と pom）の SHA-256 は、Gradle とは別に curl で Maven Central から直接取得したファイルの `sha256sum` と一致し、Central が公開する `.sha1` とも一致しました（byte-buddy の jar は Central の `.sha256` とも一致）。不要になった Byte Buddy 1.17.7・Mockito 5.24.0・Objenesis 3.3 の項目は `verification-metadata.xml` から削除しました。

Dependabot の PR の扱い:

- #14 gradle-wrapper 9.9.3: 取り込み済み（さらに新しい 9.9.4 に更新）。この PR の CI は verification-metadata と無関係に失敗していた。
- #13 / #12 mockito 5.25.0: 取り込み済み。2つを別々に適用すると mockito-core と mockito-junit-jupiter の版がずれ、どちらもチェックサム未登録で CI が失敗していたため、両方を同時に更新しチェックサムを登録した。
- #10 eclipse-temurin 26.0.2.1: **不採用**。Java 26 は短期リリースで、Java 27 の公開（2026-09）でサポートが終わっている。このリポジトリは LTS（25）を使う方針のため、25 系の最新パッチ 25.0.5.1+2 に更新した。今後同種の PR が出ないよう、`.github/dependabot.yml` で `eclipse-temurin` のメジャー更新を対象外にした（パッチ更新・digest 更新は引き続き提案される）。次の LTS（Java 29 の予定）への移行は別途互換性を確認する。

### Codespaces / Live Share のホスト構成

| 設定 | 場所 | 内容と理由 |
| --- | --- | --- |
| `ms-vsliveshare.vsliveshare` | `devcontainer.json` の extensions、`.vscode/extensions.json` | ホストのコンテナに Live Share を自動導入。ゲストはホストの言語サービスを使うため、Extension Pack for Java もコンテナに導入済みであることが前提（既存の設定のまま）。PR #8 で自動導入から外していたものを、ホストの用途のために戻した |
| `liveshare.guestApprovalRequired` | `devcontainer.json` の settings | true。リンクを知っているだけでは参加できず、ホストが参加を承認する。コンテナ固有の既定値で、ローカルの個人設定には影響しない |
| `hostRequirements` | `devcontainer.json` | 2コア / 4GB。Codespaces の最小マシンタイプで Java 拡張と Gradle が動くことを明示 |
| `customizations.codespaces.openFiles` | `devcontainer.json` | Codespace 作成時に README を開く |
| `.vsls.json` | リポジトリ直下 | `.gitignore` 対象（`build`・`.gradle` 等）はツリーから隠す。`.env` / `.env.*` は完全に除外（`.env.example` を除く） |
| ネイティブライブラリ | Dockerfile | Live Share のエージェントが必要とする OpenSSL・Kerberos・zlib・ICU・libstdc++ のうち、ベースイメージには `libssl3t64`・`zlib1g`・`libstdc++6` しかないことを、ベースイメージのレイヤーの dpkg の状態から確認。`libicu74`・`libkrb5-3`・`libgssapi-krb5-2` を明示的に追加（Kerberos は git / curl の依存でも入るが、用途を明示するため直接指定）。CI がコンテナ内で `dpkg -s` で6つすべてを確認する |

ゲストによるデバッグ・タスク・コマンド実行の許可（`liveshare.allowGuestDebugControl` など）は、ホストのコンテナで任意の処理を実行できる権限になるため既定（無効）のままです。

### GitHub CLI・基本ツールとローカルホスト（macOS / Windows）

| 項目 | 内容と理由 |
| --- | --- |
| GitHub CLI | GitHub 公式の apt リポジトリ（`https://cli.github.com/packages`）から導入。署名鍵は devcontainer-typescript と同じファイル（SHA-256 `6084d5d7bd8e288441e0e94fc6275570895da18e6751f70f057485dc2d1a811b`）をコミットし、CI が `.devcontainer/apt/SHA256SUMS` と照合する。Ubuntu noble の `gh` は古いため使わない。Dev Container Features は使わず、Dockerfile だけでイメージが決まる構成を維持。（2026-12-16 時点の記録: この PR の途中で、下記「gh の HIGH 2件への対応」のとおり公式リリース 2.107.0 のソースから `gh-build` ステージでビルドする方式に変更し、鍵と `SHA256SUMS` を削除した。2026-12-22 に apt 方式に戻した。上記「2026-12-22 gh を apt リポジトリに戻す」を参照） |
| 基本ツール | ベースイメージには git・openssh-client・curl・less が入っていない（dpkg の状態で確認）。git・curl は既存の指定に加え、openssh-client・less・jq・nano・bash-completion を追加。`unzip`・`sudo`・`locales`・`tzdata` は既存のまま |
| `/etc/gitconfig` | Ubuntu の git のシステム設定のパス。github.com の SSH の URL を HTTPS に読み替える（ホストに SSH エージェントがなくても push できる）。日本語ファイル名の表示などの既定値。`GIT_CONFIG_SYSTEM=/etc/devcontainer/gitconfig-ssh` で読み替えを外せる |
| github.com のホスト鍵 | `/etc/ssh/ssh_known_hosts`。指紋3件を CI が[公式の値](https://docs.github.com/en/authentication/keeping-your-account-and-data-secure/githubs-ssh-key-fingerprints)と照合 |
| シェルの履歴 | 名前付きボリューム `devcontainer-java-history-${devcontainerId}` を `/commandhistory` にマウント。`/etc/devcontainer/bashrc` を `~/.bashrc` から読み込む |
| タイムゾーン | `containerEnv.TZ` を `${localEnv:TZ:Asia/Tokyo}` に変更（ホストの値を優先）。イメージの既定値と `/etc/localtime` は Asia/Tokyo のまま。`scripts/verify-env.sh` は `Asia/Tokyo` 固定の確認から、有効なタイムゾーン名であることの確認に変更 |
| 改行コード | `.gitattributes` に `* text=auto eol=lf` を追加（`*.bat` は CRLF、`*.jar`・`*.gpg` はバイナリ）。`git add --renormalize .` で既存ファイルに変化がないことを確認 |
| ファイル名 | 全34ファイルで、Windows で使えない名前（末尾の空白・ピリオド、`: * ? " < > \|`、予約名、大文字小文字だけの違い）がないことをスクリプトで確認 |
| CI | `verify` ジョブを ubuntu-24.04 / windows-latest / macos-latest の matrix にし、LF でのチェックアウト、Wrapper JAR の照合、ビルドと全テスト（Windows は `gradlew.bat`）を実行。依存の Trivy 監査は Linux のみ。`devcontainer` ジョブを amd64 / arm64 の matrix にし、`devcontainers/ci`（Dev Containers CLI）で devcontainer.json どおりにビルド・起動して確認したうえで、イメージを Trivy で監査 |

以前の CI の「runner の UID でのコンテナ内ビルド」と「`vscode` ユーザーでの postCreateCommand の smoke」は、Dev Containers CLI による実際の起動（`vscode` の UID を runner に合わせ、Gradle キャッシュのボリュームをマウントし、postCreateCommand を実行）とその中での `scripts/verify-env.sh` に置き換えました。確認していた項目（`vscode` ユーザー、sudo、postCreateCommand、キャッシュのボリューム、全テスト）はすべて引き続き CI で確認します。devcontainer-python の `make doctor`、コミット前フックは取り込んでいません。

### gh の HIGH 2件への対応（2026-12-16）

> 2026-12-22 にこのソースビルドの方式は廃止し、apt に戻しました（上記「2026-12-22 gh を apt リポジトリに戻す」）。以下は当時の記録です。

PR #16 の CI（amd64 / arm64 とも同じ結果）で、Trivy 0.77.0 はイメージ全体（Ubuntu 24.04 の 155 パッケージと `gh` に含まれる Go モジュール、計 313 パッケージ）で CRITICAL 0 / HIGH 2 / MEDIUM 148 / LOW 7 を検出しました。OS パッケージの HIGH / CRITICAL は 0 件です。HIGH の2件は、追加した `gh` 2.107.0（GitHub 公式 apt リポジトリの最新版、2026-12-10）のバイナリに含まれる `golang.org/x/net` v0.63.0 のものです。MEDIUM / LOW の内訳は CI の artifact（`container-audit.json`）に保存されますが、この検証環境からは artifact を取得できないため、[security-findings.tsv](security-findings.tsv)（2026-11-19 時点の OS パッケージの記録）は更新していません。

| CVE | 対象 | 修正版 | 内容 |
| --- | --- | --- | --- |
| CVE-2026-97044 | `usr/bin/gh`（golang.org/x/net v0.63.0） | 0.64.0 | Unicode のホスト名を ASCII に変換するときのサイズ制限がない |
| CVE-2026-97047 | 同上 | 0.64.0 | 大量の trailer を返すサーバーによる問題 |

gh の trunk では 2026-12-14 に x/net を 0.64.0 へ更新済み（cli/cli `a18150f`）ですが、修正を含む gh のリリースはまだありません。Dockerfile は apt で最新の `gh` を入れるため、修正版がリリースされれば解消しますが、それまで CI が失敗し続けます。このリポジトリの方針（HIGH/CRITICAL は除外しない）を保ったまま CI を通すため、除外ファイルは追加せず、gh をソースからビルドする方式に変更しました（devcontainer-ruby と同じ方式）。

- `golang:1.27.5-trixie` を digest で固定したビルドステージで、`cli/cli` のタグ `v2.107.0` を取得し、コミット ID `402901daf95f1035868ff9b3ca73ed4e5a9c9e5c`（`git ls-remote` で確認）と一致することを確認する。
- `go get golang.org/x/net@v0.64.0` と `go mod tidy` の後、変更が `go.mod` / `go.sum` だけであることを確認する。各モジュールは `go.sum`（Go のチェックサムデータベースで検証）で固定される。
- `CGO_ENABLED=0 go build -trimpath` でビルドし、`go version -m` で x/net が v0.64.0 であることを確認して、`/usr/local/bin/gh` にコピーする。bash の補完も生成する。
- CI はコンテナ内で `gh --version` が 2.107.0 であること、`/usr/local/bin/gh` であること、補完があることを確認し、Trivy の監査（HIGH / CRITICAL で失敗）はそのまま。
- 使わなくなった apt の署名鍵・`SHA256SUMS`・apt のソース・CI の鍵の照合は削除した。
- 変更後の PR #16 の CI（コミット `717c5ab`）では、amd64 / arm64 とも Trivy の検出が CRITICAL 0 / HIGH 0 / MEDIUM 148 / LOW 7（312 パッケージ）、コンテナ内の全確認と JUnit 7件が成功。

**apt に戻す条件と手順**（2026-12-22 に実施済み。上記「2026-12-22 gh を apt リポジトリに戻す」）: x/net v0.64.0 以上を含む gh がリリースされたら（リリースの `go.mod` で確認）、`gh-build` ステージと `COPY --from=gh-build` を削除し、devcontainer-typescript と同じく署名鍵 `.devcontainer/apt/githubcli-archive-keyring.gpg`（SHA-256 `6084d5d7bd8e288441e0e94fc6275570895da18e6751f70f057485dc2d1a811b`、取得元 `https://cli.github.com/packages/githubcli-archive-keyring.gpg`）と `SHA256SUMS` を戻し、apt のソースを追加して `gh` を apt でインストールし、CI の鍵の照合と `gh --version` の期待値を更新する。

### この環境での検証（2026-12-16、Linux x64）

- ベースイメージの JDK レイヤーから取り出した Temurin 25.0.5.1+2 と Gradle 9.9.4 で、空の `GRADLE_USER_HOME` からの `./gradlew clean build`（依存のロックとチェックサムの検証が有効）、`--offline clean build`、`--configuration-cache clean test`（`Configuration cache entry stored`、テストの JVM に `-javaagent:…mockito-core-5.25.0.jar` が付く）がすべて成功。JUnit 7 tests / 0 failures / 0 errors / 0 skipped。
- `LANG=ja_JP.UTF-8 TZ=Asia/Tokyo bash scripts/verify-env.sh` が成功。`TZ=Europe/Berlin` は受け付け、存在しない名前は拒否することを確認。
- Trivy 0.77.0（チェックサムを照合したリリースバイナリ、2026-12-16 取得の DB）の `trivy fs --include-dev-deps`: `gradle.lockfile` の 16 依存、検出 0。
- `/etc/gitconfig` 相当のファイルで SSH から HTTPS への読み替えと、`gitconfig-ssh` での解除を `git ls-remote --get-url` で確認。github.com のホスト鍵の指紋3件を計算して公式の値と一致することを確認。
- actionlint 1.7.12（チェックサムを照合したリリースバイナリ）、JSON / YAML の読み込み、`bash -n`、`git diff --check` が成功。

### CI でのみ確認する項目

- Dockerfile の実際のビルド（Docker Hub のレート制限と共有の Docker デーモンのため、この環境ではビルドしていない）、`gh` のソースからのビルド、コンテナ内の各種確認、OS パッケージの Trivy 監査（amd64 / arm64）。
- Windows / macOS でのチェックアウト・ビルド・テスト。

### 未検証の項目

- Docker Desktop（macOS / Windows）上での Dev Container の起動、VS Code の GUI（拡張の導入、Java の取り込み、デバッグ、Testing ビュー、保存時整形）。
- Codespace の作成と、Live Share のセッション（開始、ゲストの承認、ゲストへの補完・診断の提供、`.env` が見えないこと、ゲストの保存で整形が動くか）。VS Code Marketplace に到達できないため、Live Share 拡張の設定定義との照合も未実施。
- 手順: Codespace（または手元の Dev Container）を開き、**Live Share: Start Collaboration Session** で共有を開始し、別アカウントのゲストが参加時に承認を求められること、Java の補完と診断が表示されること、`.env` が見えないことを確認する。

## 2026-11-19 再検証（Issue #7）

初回検証（2026-11-05、下記）から 2 週間経過し、残存検出項目の再確認期限 2026-11-12 を過ぎていたため、公式情報を再照合して更新・再監査しました。対象は PR #8 のブランチ `35da542f` に本更新を加えたものです。

- バージョン再照合: Gradle current は **9.9.1**（2026-11-10 公開、配布 ZIP SHA-256 `d8a18a7a841dd5df825d35a685fad6f2d7f12ac0c280e57b67c27b4a520ba228`、Wrapper JAR SHA-256 `621008afc4f5d59357fcf06ffa644dd5aade5e091bdc363742710445f73cdaf8`。いずれも services.gradle.org の versions API と、実ダウンロードの `sha256sum`/再生成 JAR で一致）。Commons Lang は **3.22.0**（2026-11-11 公開）。JUnit は 6.2.0-M1 がマイルストーンのため 6.1.3 を維持。Mockito は 5.24.0 のまま最新。Temurin 25 は **25.0.5.1+2** GA（`openjdk version "25.0.5.1" 2026-11-17 LTS`。`temurin25-binaries` のタグ `jdk-25.0.5.1+2` と配布 asset のメタデータで版を確認し、公開日 2026-11-18 は asset の `Last-Modified` 2026-11-18 21:05 UTC による）が公開されましたが、公式 `eclipse-temurin` イメージには 25.0.5.1 のタグがなく（Docker Hub の tags API で 0 件）、コンテナと CI の JDK を同一版に保つ方針のため今回は 25.0.5+8 を維持します。25.0.5.1 の修正内容は release notes に到達できず未確認です。2026-12-03 の再確認で公式イメージの公開を確認し、Dockerfile のタグ/digest と CI の `java-version` を同時に更新します。
- Temurin のタグ `25.0.5_8-jdk-noble` は、旧 index `sha256:95e350…`（linux/amd64 の `created` 2026-10-29T19:16Z）から全アーキテクチャが再ビルドされ（新 linux/amd64 の `created` は 2026-11-11T23:18Z）、さらに 2026-11-19 に riscv64 manifest が差し替えられて index が更新されたため、manifest digest が `sha256:95e350…` から **`sha256:8599ea2d8f71696f00dcdf46213a4b65fa97ceeaa318671fccba6b0af2727792`**（linux/amd64 manifest `sha256:16b53b71df609d3ce064b73f1d5cd869f34563dacbdfc06f038a6634385e1ab1`）に変わりました。新イメージの `/opt/java/openjdk/release` は `Temurin-25.0.5+8`、OS は Ubuntu 24.04.5 であることを layer 展開で確認し、Dockerfile の digest を更新しました。
- Wrapper は README の手順どおり 9.8.2 で 1 回、9.9.1 で 1 回 `wrapper` タスクを実行して再生成。`gradlew`/`gradlew.bat` に差分はなく、properties と JAR のみ更新。CI の JAR 検証値と `verify-env.sh` の期待バージョンを同期。
- Commons Lang 3.22.0 の jar/pom と新しい親 POM（commons-parent 107、apache 40）のチェックサムを、Gradle とは別に curl で Maven Central から直接取得した artifact の `sha256sum`（jar は Central 公開の `.sha1` とも一致）と照合。不要になった 3.21.0・commons-parent 105・apache 39 の項目は `verification-metadata.xml` から削除し、空の `GRADLE_USER_HOME` からのオンライン build（検証有効）と `--offline clean build` の両方が成功。JUnit 7 tests / 0 failures / 0 errors / 0 skipped。
- Trivy 0.76.2、2026-11-19 13:02 UTC 更新の DB。`trivy fs --include-dev-deps`: `gradle.lockfile` の 17 依存、検出 0。
- OS パッケージ監査: この管理環境には Docker デーモンがないため、新 digest のイメージを layer 展開し、Dockerfile と同じ `apt-get update && apt-get upgrade -y && apt-get install ...` を chroot で適用した rootfs を `trivy rootfs` で検査。143 パッケージ、CRITICAL 0 / HIGH 0 / MEDIUM 87 / LOW 37、修正版が DB に記載された残件 0（ベースイメージ時点で修正版のあった libc6/libc-bin/locales/perl-base の MEDIUM は upgrade で解消）。chroot 再現ではタイムゾーン設定とユーザー名変更は適用していません（件数には影響しません）。push 後の PR #9 の CI（run 44576003514）で `docker build` した実イメージに対する `trivy image` も 143 パッケージ、CRITICAL 0 / HIGH 0 / MEDIUM 87 / LOW 37 で、chroot 再現と一致しました。JUnit 7 件成功、Gradle 依存 17 件検出 0 も CI で同じ値です。
- GitHub Actions のピン: setup-java v6.2.0 → **v6.3.0**（`d1374f8ac74474200d16ef8ecee22c7ae7a51880`）、setup-trivy v0.2.6 → **v0.3.1**（`81e514348e19b6112ce2a7e3ecbafe19c1e1f567`）。checkout v7.0.1 と upload-artifact v7.0.2 は最新のまま。タグと SHA は `git ls-remote --tags` で照合。
- 2 回目の検証コメントの軽微指摘: concurrency グループをイベント種別で分離し PR のみ cancel-in-progress、`zip`/`less` を削除リストに追記、Job Summary をコードブロック化、`refresh-dependencies.sh` に実行ビットを付与、意図的ダウングレード時の手順を README に明記。
- 3 回目の敵対的検証（コミット 0991993）への対応: 上記 Temurin 25.0.5.1+2 の記録、digest 更新日の訂正、`build.gradle` の Mockito agent 解決を `jvmArgumentProviders` による遅延評価に変更（空キャッシュの `--offline help`/`wrapper` が Mockito の解決を要求しなくなることと、`-i` ログで test の `-javaagent:...mockito-core-5.24.0.jar` が付くことを確認）、`scripts/summarize-validation.py` が壊れた JSON でも `scan results unavailable` を出力して終了コード 0 になるよう修正。
- 4 回目の敵対的検証（コミット 388b488）への対応: `build.gradle` の遅延解決クロージャがスクリプトオブジェクト `configurations` を実行時に参照して configuration cache と非互換になっていた回帰を、FileCollection をクロージャ外で捕捉する形に修正（`--configuration-cache clean test` が `Configuration cache entry stored` で成功、空キャッシュの `--offline help` と `-javaagent` 付与も維持）。index 更新の説明を上記のとおり訂正。`summarize-validation.py` は壊れた JUnit XML や想定外のレポート構造でも `unavailable` を出力して終了コード 0 になるよう堅牢化。`build.gradle` のコメントを「JDK 25 では自己アタッチは警告付きで動作する」事実に合わせて修正。
- 5 回目の敵対的検証（コミット 5f2684f）: 致命・重大な指摘なし。軽微な指摘（閉包の実装ハッシュによる `:test` 再実行、履歴記述、`Severity` null の集計、箇条書きの順序、PR 本文の追従）への対応は [レビュー対応記録](review-response.md) を参照。
- 未実施: この環境での `docker build`/`docker run` の実行、Dev Containers クライアントの起動、VS Code GUI。VS Code Marketplace はこの管理環境から到達できないため再確認しておらず、README の 2026-11-05 の確認結果のままです。

以下は 2026-11-05 の初回検証記録です。

実行日: 2026-11-05。対象: `db3f25b5b5245624d8a79d059ae74dce613a852f`（Mockito テスト追加 PR #6 を含む最新 origin/main）と開発環境更新を統合した本ブランチ。追加されたテストと明示的 Java agent 設定を保持し、統合後に再検証。

## 確認済み

- Adoptium API の現行 Java 25 LTS は Temurin 25.0.5+8、Gradle current API は 9.8.2。Maven Central の release メタデータから Commons Lang 3.21.0 / JUnit 6.1.3 / Mockito 5.24.0 を確認。
- Gradle Wrapper JAR SHA-256 `3b8a25775a69158b5ad2b1d17a80a88dc7b40a352a73eb27d06c612a7ce68e98` を公式 API の wrapperChecksum と照合。
- Gradle 配布 ZIP の公式 SHA-256 `21bd5da2de49b642904077f38c0efdc7778e92b3ed0889392dca61b97e389607` を Wrapper に設定。
- Temurin 25.0.5+8 / Gradle 9.8.2 で `clean build --write-locks --write-verification-metadata sha256` 成功。JUnit: 7 tests（HelloWorld 1件、Mockito Stub/Mock/Spy 6件）、0 failures/errors。メタデータ生成後、通常のロック・チェックサム検証を有効にした `--offline clean build` も成功。
- `docker build -t devcontainer-java:issue-7 .devcontainer` 成功。ベースの manifest digest は `sha256:95e350ad1eb738f943e141640f7e3d797e483359a3b33c3864255bfd1ad71f8a`。生成イメージ ID は `sha256:7cdc8d431e6ab6d151022148000a6026ba6977c3115dc6e52ef0ee0dbc659b4b`。
- 完成イメージ内で `bash scripts/verify-env.sh` 成功。Java 25.0.5、Gradle 9.8.2、ja_JP.UTF-8、Asia/Tokyo の検証と Wrapper による `clean build` がすべて成功（JUnit 7件）。一時 Gradle キャッシュへの配布取得から開始し、ZIP チェックサムと依存チェックサムも検証。
- Trivy **0.76.2**、2026-11-05 取得の DB、`trivy fs --include-dev-deps --scanners vuln --format json ... .`: `gradle.lockfile` の17依存（Mockito と Byte Buddy/Objenesis を含む）、検出0件。
- 同ツールで `trivy image --scanners vuln --format json ... devcontainer-java:issue-7`: Ubuntu 24.04 パッケージ、CRITICAL 0 / HIGH 0 / MEDIUM 76 / LOW 20。修正版が DB に記載された残件は0件。言語依存はコンテナに同梱せずビルド時に解決するため、上記 lockfile 監査で別途カバー。Temurin JDK バイナリ本体はこの結果の対象ではなく、JDK の脆弱性なしを意味しません。
- `mockitoAgent` を含む全 configuration をロックし、agent JAR と追加依存の SHA-256 を記録。Gradle の解決戦略変更エラーを防ぐため、ロックの有効化を agent configuration の解決より先に実行。
- Bash 構文、JSON/YAML 読み込み、`git diff --check` 成功。

## 残件の追跡

MEDIUM/LOW のパッケージ別 CVE・導入版・状態は [security-findings.tsv](security-findings.tsv) に記録。現行の Ubuntu 更新をすべて適用済みで、DB に修正版の記載はありません。開発コンテナを外部公開サーバーとして使用せず、信頼できないコードは実行しない運用とし、既存 [Issue #7](https://github.com/tomohiroJin/devcontainer-java/issues/7) で追跡します。担当は Repository メンテナー、次回確認期限は **2026-12-03**（2026-11-19 の再検証で更新）。週次 CI で再検査し、修正版公開時に再ビルド・再監査してください。脆弱性が存在しないとは断定しません。

## 環境上の条件

この管理環境では Java は HTTPS_PROXY を自動使用しないため、検証コマンドにのみ Java のプロキシシステムプロパティを渡し、セッション CA を一時 trust store に取り込みました。コンテナ実行時は Docker が設定した到達可能なプロキシと read-only trust store mount を使用。資格情報・プロキシ設定・セッション証明書は Repository やイメージに保存していません。

GitHub Actions の実行と VS Code GUI（補完、デバッグ、Testing ビュー、保存時整形）はこの CLI セッションでは未確認です。README の手動確認手順を用いて確認してください。環境の公開、リモート push、Issue のクローズは行っていません。

## GitHub Actions の UID 差異への対応

CI の完成コンテナ検証では、runner の UID/GID とコンテナ既定ユーザーの UID/GID が異なり、Gradle がマウントしたプロジェクトルートへの書き込みを拒否しました。CI の `docker run` をホストと同じ UID/GID で実行し、書き込み可能な一時 `HOME` / `GRADLE_USER_HOME` を指定します。プロジェクトの一部だけを全ユーザー書き込み可能にする処理は除去しました。

UID/GID 1001:1001 所有の一時チェックアウトを用意し、同じ UID/GID のコンテナでワークフローと同じ環境・コマンドを検証しました。セッション CA/proxy は従来同様テストにのみ注入しています。

結果: `scripts/verify-env.sh` 成功、JUnit 7件すべて成功。actionlint と差分チェックも成功。
