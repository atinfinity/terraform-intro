# 環境の分け方

これまでは、1つのコードから1組のリソースを作ってきました。実際の開発では、試すための**開発環境**（dev）と、利用者が使う**本番環境**（prod）のように、同じ構成を何組か作ります。このページでは、環境どうしが影響し合わない分け方を説明し、空のバケットで試します。

## なぜ分けるのか { #why }

- 変更を開発環境で試してから、本番に反映できる
- 開発環境で失敗しても、本番のデータやサービスに影響しない
- 本番だけバージョニングを有効にするなど、環境に合った設定にできる
- 本番を変更できる人を絞れる

そのためには、リソースの名前だけでなく、**値・状態ファイル・プロジェクト**も環境ごとに分けます。

<figure markdown="span">
  ![共通のコードmodules/appを、開発用のenvs/devと本番用のenvs/prodの両方のフォルダから呼び出す図。各フォルダは自分のterraform.tfvarsを持ち、それぞれ別のプロジェクトにアプリのバケットを作り、状態ファイルも別々に記録する](images/environments.png){ .diagram }
  <figcaption>おすすめの分け方。どちらかを操作しても、もう一方の状態やリソースは変わらない</figcaption>
</figure>

## フォルダとworkspaceの使い分け { #folder-or-workspace }

環境を分ける方法は、主に2つあります。**開発と本番は、フォルダで分けましょう。** HashiCorpとGoogle Cloudの公式ドキュメントも、この方法をすすめています。

| | フォルダで分ける | workspaceで分ける |
| --- | --- | --- |
| しくみ | 環境ごとにフォルダを作り、その中で `terraform` を実行する | 1つのフォルダのまま、使う状態ファイルを切り替える |
| 今どの環境か | フォルダ名でわかる | `terraform workspace show` で確かめないとわからない |
| 状態ファイルの置き場所 | 環境ごとに別のバケットにできる | 同じバックエンドを共有する |
| `terraform.tfvars` | 環境ごとに持てる | 全部のworkspaceで同じものが読み込まれる |
| 手間 | フォルダごとに `init` が必要 | 切り替えるだけで済む |
| 向いている場面 | **開発と本番のように、長く使い、権限も分けたい環境** | 変更を試すための、一時的なコピー |

## フォルダで分ける { #folder }

コードの全体は[examples/environments](https://github.com/atinfinity/terraform-intro/tree/main/examples/environments)にあります。

```text
environments/
├── modules/
│   └── app/
│       └── main.tf                   # 共通のコード
└── envs/
    ├── dev/
    │   ├── main.tf                   # 開発用。ここで terraform を実行する
    │   └── terraform.tfvars.example  # 値の見本
    └── prod/
        ├── main.tf                   # 本番用
        └── terraform.tfvars.example
```

`modules/app` は**モジュール**です。モジュールとは、ほかのコードから呼び出して使う `.tf` のまとまりのことです。ここでは、バケットを1つ作るだけの小さなものにしています。

環境ごとの `main.tf` は、モジュールを呼び出すだけです。次は `envs/dev/main.tf` の全体です。

```hcl
terraform {
  required_version = ">= 1.0"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 8.0"
    }
  }

  # 状態ファイルの置き場所。バケット名は init のときに渡す
  backend "gcs" {
    prefix = "environments/dev"
  }
}

variable "project_id" {
  description = "この環境のプロジェクトのID"
  type        = string
}

variable "versioning" {
  description = "上書きや削除をしても、前の版を残すか"
  type        = bool
}

provider "google" {
  project = var.project_id
  region  = "us-central1"
}

module "app" {
  source = "../../modules/app"

  env        = "dev"
  project_id = var.project_id
  versioning = var.versioning
}

output "bucket_url" {
  description = "作ったバケットのURL"
  value       = module.app.bucket_url
}
```

`module` ブロックの `source` が呼び出すフォルダで、残りはモジュールの変数に渡す値です。`envs/prod/main.tf` との違いは、**`prefix` の `environments/dev` と、`env` の `"dev"` の2か所だけ**です。環境を表す値はフォルダごとに決まっているので、変数にせず、直接書いています。

!!! note "共通のコードを変えたら、両方の環境に反映する"

    `modules/app` を変えると、開発と本番の両方の `plan` に差分が出ます。先に開発で `apply` して確かめ、そのあと本番でも `plan` と `apply` を行います。

## 環境ごとの値：tfvars { #tfvars }

環境で変わる値は、それぞれのフォルダの `terraform.tfvars` に書きます。このファイルは自動で読み込まれるので、`-var-file` で選び間違えることがありません。開発用の見本は次のとおりです。

```hcl
# terraform.tfvars にコピーして使う。パスワードなどの秘密の値は書かない
project_id = "PROJECT_ID" # 開発用のプロジェクトIDに置き換える
versioning = false
```

本番用では、`versioning` が `true` です。

[状態ファイルのページ](state.md#rules)の `.gitignore` では、`*.tfvars` をGitに入れない設定にしました。扱い方は2つあります。

| 方法 | 向いている場面 |
| --- | --- |
| 見本の `terraform.tfvars.example` だけをGitに入れ、各自がコピーして使う | 公開リポジトリや、人によって値が違うとき。このサイトの例はこの方法 |
| `terraform.tfvars` そのものをGitに入れる | チームで同じ環境を使うとき。値の変更もレビューできる |

2つ目の方法では、`.gitignore` の `*.tfvars` より**下**に、例外を1行足します。`!` は「無視しない」という意味です。

```text
*.tfvars
!envs/*/terraform.tfvars
```

この例外は、`.gitignore` が `envs` と同じ階層にある場合の書き方です。Gitに入れるファイルに、パスワードなどの**秘密の値は書かないでください**。

## 状態ファイルを分ける { #state }

環境ごとに `prefix` を変えると、1つのバケットの中でも状態ファイルが分かれます。実際の環境では、さらに**バケットも分けましょう**。

| 分け方 | できること |
| --- | --- |
| `prefix` だけを分ける | 記録が混ざらない。練習や、小さな個人開発向け |
| バケットも分ける | 加えて、本番の状態ファイルを読み書きできる人を、バケットの権限で絞れる |

バケットを分けるなら、`backend` ブロックに `bucket = "本番用のバケット名"` を直接書いておくと、`init` のときに渡し間違えません。バケットを分けた場合も `prefix` は変えたままにすると、万一間違えても、別の環境の記録を読まずに済みます。

## プロジェクトも分ける { #project }

Google Cloudでは、環境ごとに**プロジェクトも分ける**のがおすすめです。

- **権限**：開発用では広めに、本番用では必要な人だけにロールを付けられる
- **影響の範囲**：ロールをプロジェクトごとに付ければ、権限のないプロジェクトのリソースは変更できない
- **料金**：環境ごとの費用がわかる

`terraform.tfvars` の `project_id` に、それぞれのプロジェクトIDを書けば、コードは同じまま別のプロジェクトに作れます。

## 試してみる { #hands-on }

練習では、開発用と本番用に**同じ練習用プロジェクトのID**を書いてかまいません。バケット名に環境の名前が入るので、重なりません。作るのは空のバケットだけなので、料金はほぼかかりません。[インストールと準備](setup.md)がまだなら、先に済ませてください。

### 1. コードと値を用意する { #prepare }

```bash
cd ~
git clone https://github.com/atinfinity/terraform-intro.git
cd ~/terraform-intro/examples/environments

cp envs/dev/terraform.tfvars.example envs/dev/terraform.tfvars
cp envs/prod/terraform.tfvars.example envs/prod/terraform.tfvars
```

`git clone` が「already exists」で止まったら、前に取得したフォルダが残っています。`git -C ~/terraform-intro pull` で最新にして、上の `cd ~/terraform-intro/examples/environments` の行から実行し直してください。

`nano envs/dev/terraform.tfvars` のように開き、**両方のファイル**の `PROJECT_ID` を、自分の練習用プロジェクトのIDに書き換えます。

### 2. 状態ファイル用のバケットを作る { #state-bucket }

練習なので、バケットは1つにして、`prefix` で分けます。

```bash
PROJECT_ID=$(gcloud config get project)
STATE_BUCKET="${PROJECT_ID}-tfstate-env"
echo "$STATE_BUCKET"
```

`自分のプロジェクトID-tfstate-env` と出ることを確かめます。違っていたら、[プロジェクトの設定](setup.md#gcloud)からやり直してください。

```bash
gcloud storage buckets create "gs://${STATE_BUCKET}" \
  --location=us-central1 \
  --uniform-bucket-level-access \
  --public-access-prevention

gcloud storage buckets update "gs://${STATE_BUCKET}" --versioning
```

!!! note "Cloud Shellを開き直したとき"

    変数や今いるフォルダは、タブを開き直すと元に戻ります。[プロジェクトの設定](setup.md#gcloud)をやり直してから、次を実行して続けてください。

    ```bash
    cd ~/terraform-intro/examples/environments
    PROJECT_ID=$(gcloud config get project)
    STATE_BUCKET="${PROJECT_ID:?プロジェクトが未設定です}-tfstate-env"
    echo "$STATE_BUCKET"
    ```

### 3. 開発環境だけに作る { #apply-dev }

`-chdir` は、指定したフォルダに移ってから実行するオプションです。どの環境を操作するかが、コマンドに必ず表れます。

```bash
terraform -chdir=envs/dev init -backend-config="bucket=${STATE_BUCKET:?STATE_BUCKETが空です}"
terraform -chdir=envs/dev plan
```

バケットの名前が `自分のプロジェクトID-dev-app` で、`Plan: 1 to add, 0 to change, 0 to destroy.` と出ることを確かめてから、反映します。

```bash
terraform -chdir=envs/dev apply
```

### 4. 本番環境にも作る { #apply-prod }

```bash
terraform -chdir=envs/prod init -backend-config="bucket=${STATE_BUCKET:?STATE_BUCKETが空です}"
terraform -chdir=envs/prod plan
```

開発用のバケットがもうあるのに、本番でも `1 to add` と出ます。状態ファイルが別なので、開発用のバケットは差分に出てきません。名前が `自分のプロジェクトID-prod-app` で、`versioning` の `enabled` が `true` であることを確かめて、反映します。

```bash
terraform -chdir=envs/prod apply
```

終わったら、状態ファイルが環境ごとにあることを確かめます。

```bash
gcloud storage ls "gs://${STATE_BUCKET:?STATE_BUCKETが空です}/environments/**"
```

`environments/dev/default.tfstate` と `environments/prod/default.tfstate` の2つが出れば成功です。

### 5. 片付ける { #cleanup }

先に、両方の環境のリソースを消します。それぞれ、消えるのがその環境のバケット1つだけであることを確かめて、`yes` と入力します。

```bash
cd ~/terraform-intro/examples/environments
terraform -chdir=envs/dev destroy
```

```bash
terraform -chdir=envs/prod destroy
```

**両方で** `Destroy complete!` と出たら、状態ファイル用のバケットの名前を確かめます。Cloud Shellを開き直した場合に備えて、変数も設定し直します。

```bash
PROJECT_ID=$(gcloud config get project)
STATE_BUCKET="${PROJECT_ID:?プロジェクトが未設定です}-tfstate-env"
echo "gs://${STATE_BUCKET}"
```

!!! danger "名前を確かめるまで、先に進まない"

    `gs://自分のプロジェクトID-tfstate-env` と出ることを確かめます。次のコマンドは、バケットを中身ごと消します。違う名前やエラーが出たら、[プロジェクトの設定](setup.md#gcloud)からやり直してください。

```bash
gcloud storage rm --recursive "gs://${STATE_BUCKET:?STATE_BUCKETが空です}"
gcloud storage ls   # -dev-app、-prod-app、-tfstate-env のバケットがなければよい
```

## workspaceを使う場面 { #workspace }

**workspace**は、1つのフォルダで複数の状態ファイルを切り替える機能です。何もしなければ、`default` という名前のworkspaceが使われています。ここは読むだけでかまいません。

| コマンド | すること |
| --- | --- |
| `terraform workspace list` | 一覧を見る（今のものに `*` が付く） |
| `terraform workspace show` | 今のworkspaceの名前を見る |
| `terraform workspace new try-labels` | 新しく作り、そこに切り替える |
| `terraform workspace select default` | 切り替える |
| `terraform workspace delete try-labels` | 消す（今使っているものと `default` は消せない）。先に、その中のリソースを `destroy` しておく |

gcsバックエンドでは、状態ファイルが `prefix/workspaceの名前.tfstate` に分かれます。たとえば、開発環境のコピーを一時的に作り、変更を試して、終わったら `destroy` して消す、という使い方に向いています。同じ名前のリソースがぶつからないように、一時的なworkspaceのときだけ、名前の末尾にworkspaceの名前（コードでは `terraform.workspace`）を足します。`default` での名前まで変えると、作成済みのバケットが作り直しになるので注意してください。

開発と本番を分けるのには向きません。切り替えを忘れたまま `apply` しやすく、状態ファイルの置き場所や権限も分けられないからです。

!!! note "HCP Terraformのworkspaceとは別のもの"

    HashiCorpのクラウドサービス「HCP Terraform」にもworkspaceがあります。そちらは、コード・変数・状態を別々に持つ、フォルダに近いものです。このページのworkspaceは、`terraform` コマンドの機能を指します。

## 間違った環境に反映しないために { #safety }

| すること | 防げること |
| --- | --- |
| `-chdir=envs/dev` のように、コマンドに環境を書く | 今いるフォルダの勘違い |
| `yes` の前に、`plan` の件数・リソース名・プロジェクトIDを見る | 別の環境への反映、思わぬ削除 |
| プロジェクトと状態ファイルのバケットを分け、本番の権限を絞る | 間違えて実行しても、権限がなければ変更できない |
| 本番への反映は、人の手元ではなくCI/CDから行う | 手元の設定違いや、確認の漏れ |
| `-auto-approve` を手元で使わない | 確認なしの反映 |

CI/CD（変更を自動で確かめて反映するしくみ）は、[CI/CDでplanとapply](tutorial-cicd.md)で扱います。

!!! tip "確かめたplanを、そのまま反映する"

    `plan` の結果をファイルに保存すると、確かめた内容だけを反映できます。

    ```bash
    terraform -chdir=envs/prod plan -out=tfplan
    terraform -chdir=envs/prod apply tfplan
    ```

    保存したファイルを渡すと、`apply` は**確認を求めずに**始まります。先に `plan` の表示をよく読んでください。このファイルには秘密の値がそのまま入ることがあるので、`tfplan` も `.gitignore` に足し、使い終わったら消します。

## よくあるつまずき { #troubleshooting }

| 症状 | よくある原因 | 対処 |
| --- | --- | --- |
| `var.project_id` や `var.versioning` の入力を求められる | `terraform.tfvars` がない。見本の `.example` は読み込まれない | 環境のフォルダに `terraform.tfvars` という名前でコピーする |
| バケット名が正しくないというエラーが出る | `terraform.tfvars` の `PROJECT_ID` を書き換えていない | 自分のプロジェクトIDに書き換える。`plan` では気づけないことがあるので、表示されたバケット名を見る |
| `TF_VAR_project_id` を変えても、プロジェクトが変わらない | 環境変数より `terraform.tfvars` が優先される | `terraform.tfvars` のほうを直す |
| 作ったはずのものが、`plan` でまた `+` になる | 別の環境のフォルダやworkspaceを見ている。または状態ファイルのバケットが違う | `apply` せずに止まり、`-chdir` の値、`terraform workspace show`、`init` で渡したバケット名を確かめる |
| 本番用の `terraform.tfvars` がGitに入らない | `.gitignore` の `*.tfvars` で無視されている | 秘密の値がないことを確かめて、[例外を足す](#tfvars) |
| `Module not installed` | モジュールを足したあと、`init` していない | その環境のフォルダで `terraform init` を実行する |

言葉の意味を見直したいときは、[用語集](glossary.md)を見てください。
