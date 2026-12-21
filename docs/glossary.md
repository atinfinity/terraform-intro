# 用語集

このサイトに出てくる用語を、分類ごとにまとめました。コマンドの表示やエラーメッセージでも探せるように、英語名も載せています。

| 分類 | 用語 | 英語 | 意味 |
| --- | --- | --- | --- |
| 基本 | Infrastructure as Code | Infrastructure as Code (IaC) | インフラの構成をコードで書き、そのコードから作る方法 |
| 基本 | Terraform | Terraform | HashiCorpが開発するIaCのツール |
| 基本 | OpenTofu | OpenTofu | ライセンス変更前のTerraformから分かれた、オープンソースのツール |
| 基本 | プロバイダ | Provider | Google Cloudなどの各サービスを操作するプラグイン。Google Cloud用は `hashicorp/google` |
| 基本 | Terraform Registry | Terraform Registry | プロバイダやモジュールなどを配布する公式サイト。ドキュメントもここで読める |
| 基本 | リソース | Resource | Terraformで管理する対象。バケットやVMなど |
| 流れ | init | terraform init | フォルダを準備し、プロバイダをダウンロードするコマンド |
| 流れ | plan | terraform plan | 何を作る・変える・消すかを表示するコマンド。リソースは変わらない |
| 流れ | apply | terraform apply | 差分を確かめてから反映するコマンド |
| 流れ | destroy | terraform destroy | Terraformで作ったものを、まとめて消すコマンド |
| 流れ | fmt | terraform fmt | コードの書式を標準の形にそろえるコマンド |
| 流れ | graph | terraform graph | リソースの依存関係を、DOTという図の書式で表示するコマンド |
| 流れ | validate | terraform validate | コードの文法を確かめるコマンド |
| 流れ | console | terraform console | 式を1行ずつ打って、結果を確かめるコマンド |
| 流れ | 静的チェック | Static analysis | コードを動かさずに読んで、間違いや危ない設定を見つけること。TFLintやTrivyを使う |
| 流れ | test | terraform test | コードが、自分で決めたルールを守っているかを確かめるコマンド |
| 流れ | モック（代役） | Mock provider | テストで、本物のプロバイダの代わりをするもの。`mock_provider` で書く |
| 流れ | 作り直し | Replacement | 一度消して作り直す変更。`plan` では `-/+` と表示され、データが消えることがある |
| 流れ | -chdir | -chdir | 指定したフォルダに移ってから、Terraformのコマンドを実行するオプション |
| 流れ | 保存したplan | Saved plan file | `plan -out=ファイル名` で保存した差分。`apply` に渡すと、確認なしで反映される。秘密の値が入ることがあるので、Gitに入れない |
| 書き方 | HCL | HashiCorp Configuration Language | Terraformのコードの書式 |
| 書き方 | ブロック | Block | `resource "種類" "名前" { ... }` のような、設定のまとまり |
| 書き方 | 引数 | Argument | ブロックの中の `名前 = 値` |
| 書き方 | 変数 | Input variable | 外から受け取る値。`variable` で定義し、`var.名前` で使う |
| 書き方 | sensitive | sensitive | 値を画面に出さない指定。状態ファイルには値がそのまま残る |
| 書き方 | ローカル値 | Local value | コードの中で使う値に付けた名前。`locals` で定義し、`local.名前` で使う |
| 書き方 | 出力 | Output value | 作ったあとに取り出す値。`output` で定義する |
| 書き方 | 参照 | Reference | ほかのブロックの値を使うこと。作る順番もここから決まる |
| 書き方 | 依存関係 | Dependency | あるリソースを作るのに、別のリソースが先に必要だという関係。参照から自動で決まる |
| 書き方 | depends_on | depends_on | 参照で表せない依存関係を、手で足す指定 |
| 書き方 | templatefile | templatefile | ひな形のファイルに値を埋め込み、文字列にする関数 |
| 書き方 | for_each | for_each | 集まりの要素ごとに、リソースを1つずつ作る指定 |
| 書き方 | count | count | 個数を指定して、同じリソースを並べる指定。番号で区別する |
| 書き方 | for式 | for expression | リストやマップから、新しい集まりを作る式 |
| 書き方 | tfvarsファイル | Variable definitions file | 変数の値を書くファイル。`terraform.tfvars` は自動で読み込まれる |
| 書き方 | モジュール | Module | リソースのまとまりに入力変数と出力を付けて、部品として使い回すしくみ。`module` ブロックで呼び出す |
| 書き方 | ルートモジュール | Root module | `terraform` コマンドを実行するフォルダのコード |
| 書き方 | 子モジュール | Child module | ほかのモジュールから呼び出されるモジュール |
| 書き方 | source | source | `module` ブロックで、モジュールの場所を指定する引数。変えたら `init` が必要 |
| 書き方 | lifecycle | lifecycle | リソースごとに、変更や削除の扱い方を決めるブロック |
| 書き方 | prevent_destroy | prevent_destroy | そのリソースを消す計画をエラーにする設定。ブロックごと消すと効かない |
| 書き方 | ignore_changes | ignore_changes | 指定した引数の差分を無視する設定 |
| 状態 | 状態ファイル | State (tfstate) | Terraformが作ったものの記録。秘密の値が入ることがあるので、Gitに入れない |
| 状態 | バックエンド | Backend | 状態ファイルの置き場所の設定。Cloud Storageなら `backend "gcs"` |
| 状態 | ロック | State locking | 同時に変更されないよう、実行中は状態ファイルを1人だけが使えるようにする仕組み |
| 状態 | ドリフト | Drift | 手で変更したなどの理由で、コードと実物がずれた状態 |
| 状態 | ロックファイル | Dependency lock file | 選ばれたプロバイダのバージョンの記録（`.terraform.lock.hcl`）。状態のロックとは別のもので、Gitに入れる |
| 状態 | prefix | prefix | `gcs` バックエンドで、バケットの中の状態ファイルの置き場所を分ける指定 |
| 状態 | workspace | CLI workspace | 1つのフォルダで、複数の状態ファイルを切り替える機能。HCP Terraformのworkspaceとは別のもの |
| 状態 | インポート（取り込み） | Import | すでにある実物を、Terraformの管理に入れること。`import` ブロックで書く。[課金なしで試せる](import-local.md) |
| 状態 | インポートID | Import ID | `import` ブロックの `id` に書く、実物を指す文字列。書き方はリソースの種類ごとに違う |
| 状態 | 設定の生成 | Config generation | `terraform plan -generate-config-out=ファイル名` で、取り込む実物から `resource` ブロックの下書きを作る機能 |
| 状態 | movedブロック | moved block | リソースの名前が変わったことを伝える書き方。作り直しを防ぐ |
| 状態 | removedブロック | removed block | リソースを管理から外す書き方。`destroy = false` を付けると実物は残る |
| CI/CD | CI/CD | Continuous Integration / Continuous Delivery | コードの確認や反映を自動で行う仕組み |
| CI/CD | プルリクエスト | Pull request | GitHubで、変更をマージする前に提案して確認してもらう機能 |
| CI/CD | GitHub Actions | GitHub Actions | GitHubに付いている、自動実行の仕組み |
| CI/CD | ワークフロー | Workflow | GitHub Actionsの実行手順を書いたファイル。`.github/workflows/` に置く |
| Google Cloud | プロジェクト | Project | リソースや料金をまとめる単位 |
| Google Cloud | バケット | Bucket | Cloud Storageで、ファイルを入れる入れ物。名前は世界で一意 |
| Google Cloud | オブジェクト | Object | バケットに置いたファイル |
| Google Cloud | バージョニング | Object Versioning | 上書きや削除をしても、前の版のオブジェクトを残す設定 |
| Google Cloud | ロール | Role | 権限をまとめたもの。ユーザーやサービスアカウントに付ける |
| Google Cloud | VPCネットワーク | VPC network | Google Cloudの中に作る、自分専用のネットワーク |
| Google Cloud | サブネット | Subnet | VPCネットワークの中の、IPアドレスの範囲。リージョンごとに作る |
| Google Cloud | ゾーン | Zone | リージョンの中の区画。VMはどれか1つのゾーンに作る |
| Google Cloud | 外部IPアドレス | External IP address | インターネットから届くIPアドレス。VMで使っている間は料金がかかる |
| Google Cloud | 起動スクリプト | Startup script | VMの起動時に自動で実行されるスクリプト |
| Google Cloud | ファイアウォールルール | Firewall rule | どの通信を通すかを決める設定 |
| Google Cloud | ネットワークタグ | Network tag | VMに付ける札。ファイアウォールルールの対象を選ぶのに使う |
| Google Cloud | ラベル | Label | リソースに付ける、分類用の名前と値の組 |
| Google Cloud | Cloud Shell | Cloud Shell | ブラウザで使えるターミナル。gcloudが最初から入っている |
| Google Cloud | ADC（アプリケーションのデフォルト認証情報） | Application Default Credentials | Terraformなどのプログラムが自動で探して使う認証情報 |
| Google Cloud | サービスアカウント | Service account | 人ではなくプログラムが使うID |
| Google Cloud | カスタムロール | Custom role | 必要な権限だけを選んで作るロール |
| Google Cloud | Workload Identity連携 | Workload Identity Federation | 外部の身分証を確かめて一時的な認証情報を渡し、キーなしで認証する仕組み |
| Google Cloud | OIDCトークン | OpenID Connect token | GitHub Actionsなどが実行ごとに受け取る、短時間だけ有効な身分証 |

Google Cloudの用語は、[Google Cloud入門の用語集](https://atinfinity.github.io/google-cloud-intro/glossary/)にもまとめています。
