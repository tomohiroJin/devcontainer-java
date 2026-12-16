# Java 開発用 DevContainer

VS Code と Dev Containers 拡張を用意し、このディレクトリを `Dev Containers: Reopen in Container` で開きます。初回はネットワーク接続が必要です。

```bash
./gradlew --version
bash scripts/verify-env.sh
./gradlew test
```

Java は Temurin 25 LTS、Gradle は **同梱の Wrapper** を使います。グローバル Gradle や SDKMAN! のインストールは不要です。`JAVA_HOME=/opt/java/openjdk`、非 root ユーザー `vscode`、ロケール `ja_JP.UTF-8` です。タイムゾーンはホストの環境変数 `TZ` があればその値、なければ `Asia/Tokyo` です。

GitHub Codespaces でも同じ構成で開けます（2コア / 4GB 以上）。複数人での共同編集は [Live Share で共同編集する](#live-share-で共同編集する) を参照してください。

## ホストの OS ごとの注意点

- **macOS**: Docker Desktop などを使います。Apple シリコンでは arm64、Intel では amd64 のイメージがビルドされます。どちらも CI でビルドと全チェック（`scripts/verify-env.sh`、同梱ツール、OS パッケージ監査）を実行しています。
- **Windows**: Docker Desktop の WSL 2 バックエンドを使います。リポジトリは WSL 側（例: `~/src`）にクローンして `code .` で開くか、**Dev Containers: Clone Repository in Container Volume** を使うと、ファイル操作と Gradle のビルドが速く安定します。Windows 側（`C:\`）に置いたままでも動作しますが、遅くなります。
- **改行コード**: `.gitattributes` で全ファイルを LF に固定しています（`gradlew.bat` などの `*.bat` だけは CRLF）。`core.autocrlf` の設定に関係なく、Windows でも LF でチェックアウトされます（CI で確認）。
- **コンテナを使わない場合**: Temurin 25 と同梱の Wrapper があれば、Linux / macOS は `./gradlew build`、Windows は `gradlew.bat build` で同じビルドとテストを実行できます。CI で Linux / Windows / macOS の3つで確認しています。
- **Gradle のキャッシュ**: コンテナの `~/.gradle` は名前付きボリューム `devcontainer-java-gradle-cache` です。ホストの `~/.gradle` とは共有しません。

## 構成と更新方針

| 対象 | 変更前 | 採用版 | 理由 |
| --- | --- | --- | --- |
| ベース OS | Ubuntu 24.04 | Ubuntu 24.04 noble | LTS の安定性を維持、標準セキュリティ保守は 2029年5月まで |
| JDK | SDKMAN! `25-open` | Eclipse Temurin 25.0.5.1+2 LTS | 配布元・パッチを明示した公式イメージ。25 の toolchain を維持。2026-12-16 に公式 `eclipse-temurin` イメージの 25.0.5.1 を確認して更新。Java 26（短期リリース）への更新は不採用 |
| Gradle | 9.6.1、Wrapper properties のみ | 9.9.4、完全な Wrapper | 公式 current stable（2026-12-10）、JDK 25 実行対応、配布 ZIP の SHA-256 検証 |
| Commons Lang | 3.20.0 | 3.22.0 | Maven Central の最新 release |
| JUnit Jupiter/Platform | 6.1.2 | 6.1.3 | Maven Central の最新安定 release。6.2.0-M1 はマイルストーンのため不採用 |
| Mockito Core/JUnit integration/Java agent | 5.23.0 | 5.25.0 | 追加された Stub/Mock/Spy テストを維持し Maven Central の最新 release に統一。推移的依存は Byte Buddy 1.18.17 になり、Objenesis は Mockito 5.25.0 の依存から外れた |
| GitHub CLI | なし | 2.107.0（公式リリースのソースからビルド） | 最新リリースのバイナリが含む `golang.org/x/net` v0.63.0 に HIGH 2件があるため、x/net だけを v0.64.0 に上げてビルド。x/net >= v0.64.0 を含む gh がリリースされたら GitHub 公式 apt リポジトリに戻す（下記） |

初回調査日は 2026-11-05、再調査日は 2026-11-19 と **2026-12-16**。JDK は Java 26/27 などの短期リリースより既存の LTS 方針を優先します。Dependabot の Docker 更新は `eclipse-temurin` のメジャー更新（26 など）を対象外にし、25 系のパッチ更新だけを提案させます。パッチは定期更新し、次の LTS 移行は別途互換性を検証します。コンテナ OS の修正は `apt-get upgrade` と `docker build --pull` で取り込みます。ベースイメージはタグと manifest digest を固定します。同じタグが再ビルドされて digest が変わることがあるため、Dependabot の docker 更新または手動で digest を追従します。OS パッケージはビルド時に更新されるため、ビット単位の再現性ではありません。

- [Temurin 25 公式リリース](https://github.com/adoptium/temurin25-binaries/releases)
- [Adoptium 現行 JDK メタデータ](https://api.adoptium.net/v3/assets/latest/25/hotspot?architecture=x64&image_type=jdk&os=linux)
- [Gradle current stable](https://services.gradle.org/versions/current)、[Java 互換表](https://docs.gradle.org/current/userguide/compatibility.html)
- [Commons Lang リリース情報](https://repo.maven.apache.org/maven2/org/apache/commons/commons-lang3/maven-metadata.xml)
- [Mockito リリース情報](https://repo.maven.apache.org/maven2/org/mockito/mockito-core/maven-metadata.xml)
- [JUnit リリース情報](https://repo.maven.apache.org/maven2/org/junit/jupiter/junit-jupiter/maven-metadata.xml)
- [Ubuntu リリースとサポート期間](https://ubuntu.com/about/release-cycle)

追加された Mockito の Stub/Mock/Spy テストはそのまま保持しています。JDK 25 の動的自己アタッチに依存しないよう、`mockitoAgent` configuration から同じ版の Mockito を `-javaagent` で明示的に接続します。

`gradle.lockfile` で `mockitoAgent` を含む推移的依存も固定し、`gradle/verification-metadata.xml` で取得ファイルのチェックサムを検証します。更新時は以下を実行し、公式情報と差分を照合してください。生成したチェックサムは初回取得内容に対する固定であり、提供元の正当性確認に代わるものではありません。

Dependabot の Gradle PR は更新候補です。未登録バージョンは通常 CI の厳格な検証で失敗します。メンテナーは PR の差分・提供元を確認した後、資格情報を持たない隔離されたチェックアウトで次を実行します。Gradle のビルドスクリプトはコードを実行するため、未知の PR を資格情報付き環境で実行しないでください。

```bash
bash scripts/refresh-dependencies.sh
```

これは `mockitoAgent` を含むロックと **候補** の SHA-256 を生成し、オフライン build と差分表示まで行います。ロックは厳格な制約として働くため、意図的なダウングレードもこのスクリプトを通してロックに反映してください。古いバージョンの不要になったチェックサム項目は手動で削除し、キャッシュのない状態での build で検証します。生成値を自動承認しません。新しい artifact の配布元・公式公開ハッシュ/署名・バージョンを独立照合し、追加された POM/BOM を含むメタデータをレビューしてから、監査結果とともに同じ PR にコミットしてください。通常 CI はこのスクリプトや `--write-verification-metadata` を実行せず、未登録/改変依存を拒否します。Dependabot の lockfile 更新可否に依存せず、この確認を必須とします。

Gradle 自体の更新では、公式の **配布 ZIP と Wrapper JAR の SHA-256** を先に取得・照合します。`NEW_VERSION` と `OFFICIAL_SHA256` は実際の値に置き換えてください。

```bash
./gradlew wrapper --gradle-version NEW_VERSION --distribution-type bin --gradle-distribution-sha256-sum OFFICIAL_SHA256
./gradlew wrapper --gradle-version NEW_VERSION --distribution-type bin --gradle-distribution-sha256-sum OFFICIAL_SHA256
```

1回目は既存 Gradle で配布設定を更新し、2回目は新しい Gradle で JAR/スクリプトを再生成します。更新した Wrapper JAR は公式 `https://services.gradle.org/distributions/gradle-VERSION-wrapper.jar.sha256` と照合し、CI の JAR 検証値・環境検証の期待バージョンも更新してください。スクリプトは生成物を手編集しません。その後、上記依存更新スクリプトと監査を実行します。JDK 更新では Dockerfile のタグ・digest と CI の `java-version` を同時に更新し、[Temurin セキュリティ情報](https://adoptium.net/security/)も確認します。

PGP 署名検証は現状無効です。単に有効化するだけでは未署名 artifact と鍵の信頼判断を解決できないため、信頼する鍵の独立確認・固定と全依存の署名対応の棚卸しを別途行ってから導入します。現在のチェックサム検証を出所の認証とは扱いません。

## VS Code 拡張

Dev Container の自動導入と `.vscode/extensions.json` の推奨を一致させています。

- **Live Share** (`ms-vsliveshare.vsliveshare`): ホストとして共同編集を始めるための拡張。コンテナに自動導入し、ゲストの参加にはホストの承認を必須にしています（下記）。
- **Extension Pack for Java** (`vscjava.vscode-java-pack`): Microsoft の Java ガイドが推奨する構成。Red Hat Java Language Support、Java Debugger、Test Runner、Project Manager、Maven/Gradle サポートを含みます。パックと個別拡張の重複指定は避けます。
- **EditorConfig** (`EditorConfig.EditorConfig`): エディター規約を共有するための補助拡張。

「デファクトスタンダード」は公式規格ではありません。Java Pack は Microsoft の公式ガイドと現行パック定義を根拠に採用しています。2026-11-05 に Marketplace の公開・検証済み提供元を確認しました（最終更新 2026-10-14）。[Java ガイド](https://code.visualstudio.com/docs/java/java-tutorial)、[パック定義](https://github.com/microsoft/vscode-java-pack/blob/main/package.json)、[Marketplace](https://marketplace.visualstudio.com/items?itemName=vscjava.vscode-java-pack)。

`java.home` を除去し、`java.jdt.ls.java.home`、JavaSE-25 runtime、Gradle 実行 JDK を同じパスに統一しました。整形は `redhat.java` に統一します。Checkstyle はビルドにルールがないため自動導入しません。GitLens、Markdown/YAML 支援などは必要な利用者が任意に導入できます。Live Share は Issue #15 でコンテナへの自動導入に戻しました。

手動確認: Java プロジェクトの取り込み、補完・定義ジャンプ、ブレークポイント実行、Testing ビューの JUnit 実行、保存時整形を確認してください。GUI 動作は CLI テストでは確認できません。

## Live Share で共同編集する

コンテナには **Live Share**（`ms-vsliveshare.vsliveshare`）を導入済みです。誰かひとりがホストになり、ほかの人はゲストとして参加します。ホストは、手元の Dev Container（macOS / Windows / Linux）でも、GitHub Codespaces でも構いません。

ホストの手順:

1. ローカルの場合は、上の手順で **Dev Containers: Reopen in Container** を実行します。Codespaces の場合は、GitHub のリポジトリページで **Code → Codespaces → Create codespace** を実行します（2コア / 4GB 以上。`hostRequirements` で指定）。
2. `postCreateCommand`（Gradle キャッシュの所有者設定と `./gradlew --version`）が終わり、Java のプロジェクトの取り込みが完了するのを待ちます。
3. コマンドパレットから **Live Share: Start Collaboration Session** を実行し、GitHub か Microsoft のアカウントでサインインします。
4. 表示された招待リンクをゲストに共有します。ゲストの参加時にはホストの承認が必要です（`liveshare.guestApprovalRequired: true`）。

ゲスト側に必要なのは Live Share 拡張を入れた VS Code（またはブラウザー）だけで、Docker や JDK は不要です。ゲストの OS も問いません。補完・診断・定義ジャンプは、ホストのコンテナの Java 拡張（Extension Pack for Java）から提供されます。

- `.vsls.json` により、`.env` / `.env.*`（`.env.example` を除く）はゲストに公開されません。`.gitignore` の対象（`build/`・`.gradle/` など）はツリーに表示しません。
- ゲストにデバッグやタスクの操作を許可する設定は、既定で無効です。ターミナルは読み取り専用で共有されます。ビルドやテストはホストが実行してください。
- コミットと push はホストが行います。Git と GitHub への認証はホストのコンテナのものが使われます（[Git と GitHub CLI](#git-と-github-cli)）。
- 保存時の整形（`redhat.java` の formatOnSave・import の整理）は、ゲストの保存では動かない可能性があります（このリポジトリでは未確認）。コミット前にホストが該当ファイルを開いて保存し直すか、**Format Document** を実行してください。

## Git と GitHub CLI

コンテナには Git、OpenSSH クライアント、**GitHub CLI（`gh`）**、curl、jq、less、nano、bash の補完が入っています。ベースイメージ（`eclipse-temurin` の Ubuntu noble）にはどれも入っていないため、Dockerfile で追加しています。`gh` は公式リリース（2.107.0）のソースから Dockerfile 内でビルドし（下記）、それ以外は Ubuntu の公式パッケージです。

- **名前とメールアドレス**: VS Code がホストの `~/.gitconfig` をコンテナにコピーします。ホストで未設定の場合（Windows で設定が WSL と Windows の片側にしかない場合を含む）は、コンテナで `git config --global user.name` / `user.email` を設定してください。コンテナを作り直すと消えるので、ホスト側にも設定しておくと確実です。
- **HTTPS の認証**: VS Code がホストの認証情報をコンテナに中継します。うまくいかないときは、コンテナで `gh auth login` を実行し、続けて `gh auth setup-git` を実行すると、Git が `gh` の認証を使います。Codespaces では認証情報が最初から用意されています。
- **SSH でクローンした場合**: `/etc/gitconfig` で、`git@github.com:` の URL を HTTPS に読み替えています。ホストに SSH エージェントがなくても、上の HTTPS の認証で push できます。`.git/config` の URL は書き換えないので、ホスト側は SSH のままです。コンテナでも SSH を使う場合は、ホストで SSH エージェントに鍵を登録したうえで、`export GIT_CONFIG_SYSTEM=/etc/devcontainer/gitconfig-ssh` を設定します。github.com のホスト鍵は `/etc/ssh/ssh_known_hosts` に登録済みです。
- **既定値**: 日本語のファイル名をそのまま表示（`core.quotepath=false`）、`init.defaultBranch=main`、`diff.algorithm=histogram` など。ホストからコピーされた `~/.gitconfig` とリポジトリの設定が優先されます。
- **シェルの履歴**: 名前付きボリューム（`/commandhistory`、コンテナごとに別）に保存するので、コンテナを作り直しても残ります。エイリアスは `gs`（`git status --short --branch`）、`gd`（`git diff`）、`gl`（`git log` の1行グラフ表示）です。
- **タイムゾーン**: ホストに環境変数 `TZ` があればその値、なければ `Asia/Tokyo` です。`scripts/verify-env.sh` は `TZ` が有効なタイムゾーン名であることを確認します。

`gh` の導入元: 公式リリース 2.107.0 のバイナリ（2026-12-16 時点の最新）は `golang.org/x/net` v0.63.0 を含み、Trivy が HIGH 2件（CVE-2026-97044 / CVE-2026-97047、修正版 v0.64.0）を検出します。CI の監査は HIGH / CRITICAL を除外せずに失敗させる方針のため、Dockerfile の `gh-build` ステージで、タグ `v2.107.0` をコミット ID と照合して取得し、x/net だけを v0.64.0 に上げて（`go.mod` / `go.sum` 以外が変わらないことを確認）ビルドし、ビルドしたバイナリの x/net の版も確認しています。ビルド用の `golang` イメージは digest で固定し、Dependabot の docker 更新の対象です。**x/net v0.64.0 以上を含む gh がリリースされたら**、`gh-build` ステージを削除し、GitHub 公式の署名付き apt リポジトリ（`https://cli.github.com/packages`、署名鍵をリポジトリに固定して CI で SHA-256 を照合する方式）に戻してください。手順は [検証記録](docs/maintenance-validation.md) を参照してください。

## セキュリティと CI

GitHub Actions は main への push/PR/毎週月曜/手動で実行します。`verify` ジョブは Linux（ubuntu-24.04）・Windows・macOS で LF でのチェックアウト、Wrapper JAR の検証、Wrapper によるビルドと全テスト（Windows は `gradlew.bat`）を行い、Linux では Trivy の Gradle 依存スキャンも行います。`devcontainer` ジョブは amd64（ubuntu-latest）と arm64（ubuntu-24.04-arm）のそれぞれで、Dev Containers CLI（`devcontainers/ci`）が devcontainer.json どおりにコンテナをビルド・起動し、その中で `scripts/verify-env.sh`・同梱ツール・Git の既定設定・github.com のホスト鍵の指紋・Live Share の前提ライブラリを確認したうえで、イメージの OS パッケージを Trivy でスキャンします。concurrency グループはイベント種別と ref の組で分け、PR では同一 ref の古い実行をキャンセルし、main への push・定期・手動実行は互いに取り消しません。Temurin JDK バイナリ本体はこの Trivy 検査の対象ではありません。JDK は公式セキュリティ情報とタグ/digest の更新を確認し、CI の Java 指定と同期します。HIGH/CRITICAL を検出した場合は未修正版でも PR/週次 CI を失敗させます。これは意図した方針です。発生時は影響と修正版/回避策を調査し、必要ならメンテナーが明示的に方針を見直します。一律の ignore-unfixed や期限なし除外は追加しません。Dependabot は Gradle/Docker/Actions を毎週確認します。Actions はコミット SHA を固定しています。専用の Dev Container Features はありません。Dev Containers CLI が `vscode` の UID を runner に合わせ、Gradle キャッシュと履歴のボリュームをマウントし、実際の postCreateCommand（sudo による chown を含む）を実行するため、これらも CI で確認されます。VS Code（GUI）からの起動・拡張の導入・Live Share のセッションは引き続き手動確認です。テスト件数と監査の全 severity 件数は実際の XML/JSON を集計し、ログ・Job Summary（コードブロック）・artifact に保存します。

```bash
./gradlew clean build
trivy fs --include-dev-deps --scanners vuln --severity HIGH,CRITICAL --exit-code 1 .
docker build --pull -t devcontainer-java:audit .devcontainer
trivy image --scanners vuln --severity HIGH,CRITICAL --exit-code 1 devcontainer-java:audit
```

監査結果と実行環境の制約は [検証記録](docs/maintenance-validation.md) を参照してください。脆弱性が残る場合は CVE/GHSA、影響、修正版、回避策、担当、期限を追跡します。未公開の機密情報は公開 Issue に記載しません。

MIT License: [LICENSE](LICENSE)
