# terraform test でコードを確かめる

`terraform test` は、コードが思ったとおりに動くかを自動で確かめるコマンドです。このページでは、Google Cloudの**代役**（モック）を使います。**課金の設定も、認証も、プロジェクトもいりません。** 所要時間は15〜20分程度です。

[HCLの基本](hcl.md)を読み、Terraformを[インストール](setup.md#install)してから始めてください。コマンドはbashやzsh用です。Windowsでは、Cloud Shell、WSL、Git Bashのどれかを使ってください。

## 何のために使うのか { #why }

`fmt`、`validate`、`plan` でも、コードの確認はできます。`terraform test` は、**自分で決めたルールが守られているか**を確かめるのに使います。

| コマンド | 確かめること | 例 |
| --- | --- | --- |
| `terraform fmt -check` | 書式 | 字下げがそろっているか |
| `terraform validate` | 文法や引数の名前 | 引数名の書き間違いがないか |
| `terraform test` | **自分で決めたルール** | 本番のバケットは、前の版を残す設定か |
| `terraform plan` | 実物との差分 | 今ある環境の何が変わるか |

一度書いておけば、あとでコードを直したときに、うっかりルールを壊してもすぐに気づけます。

## ステップ1：コードを用意する { #code }

専用のフォルダを作ります。

```bash
mkdir -p ~/tf-testing/tests && cd ~/tf-testing
```

次の内容を `main.tf` という名前で保存します。

```hcl
terraform {
  required_version = ">= 1.7" # テストの mock_provider に必要

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 8.0"
    }
  }
}

variable "project_id" {
  description = "リソースを作るプロジェクトのID"
  type        = string
}

variable "env" {
  description = "環境の名前"
  type        = string
  default     = "dev"

  validation {
    condition     = contains(["dev", "prod"], var.env)
    error_message = "env には dev か prod を指定してください。"
  }
}

provider "google" {
  project = var.project_id
  region  = "us-central1"
}

resource "google_storage_bucket" "app" {
  name     = "${var.project_id}-${var.env}-app"
  location = "US-CENTRAL1"

  uniform_bucket_level_access = true
  public_access_prevention    = "enforced"

  versioning {
    enabled = var.env == "prod" # 本番だけ、前の版を残す
  }
}
```

このコードで守りたいルールは、次の3つです。これをテストにします。

1. バケット名に、プロジェクトIDと環境の名前が入り、公開できない設定になっている
2. 本番（`prod`）では、バージョニングが有効になっている
3. `dev` と `prod` 以外の環境名は、受け付けない

## ステップ2：テストを書く { #write }

テストは、`tests` フォルダの中に、`.tftest.hcl` で終わる名前のファイルで書きます。次の内容を `tests/bucket.tftest.hcl` という名前で保存します。

```hcl
# Google Cloudの代役を使う。認証も接続もしない
mock_provider "google" {}

# すべてのテストに渡す変数
variables {
  project_id = "my-project"
}

run "dev_bucket" {
  command = plan

  assert {
    condition     = google_storage_bucket.app.name == "my-project-dev-app"
    error_message = "バケット名に、プロジェクトIDと環境の名前が入っていません。"
  }

  assert {
    condition     = google_storage_bucket.app.public_access_prevention == "enforced"
    error_message = "バケットを公開できる設定になっています。"
  }
}

run "prod_keeps_old_versions" {
  command = plan

  variables {
    env = "prod"
  }

  assert {
    condition     = google_storage_bucket.app.versioning[0].enabled
    error_message = "本番なのに、バージョニングが無効です。"
  }
}

run "reject_unknown_env" {
  command = plan

  variables {
    env = "stg"
  }

  # var.env の検査で止まれば、テストは成功
  expect_failures = [var.env]
}
```

| 書いてあること | 意味 |
| --- | --- |
| `mock_provider` | 本物のプロバイダの代わりに、代役を使う |
| `variables` | テストで使う変数の値。`run` の中に書くと、そのテストだけに効く |
| `run` | テスト1つ。上から順に実行される |
| `command = plan` | `plan` までを試す |
| `assert` | `condition` が `true` なら成功。`false` なら `error_message` を出して失敗する |
| `expect_failures` | ここに書いた検査で**止まれば成功**とする |

`versioning[0]` の `[0]` は、「1つ目の `versioning` ブロック」という意味です。

!!! danger "mock_provider と command = plan を忘れない"

    `command` を書かないと、初期値の **`apply`** になります。`mock_provider` もないと、認証が済んだ環境では、**テストのたびに本物のリソースを作り、終わると消します**。料金がかかることもあります。このページのように、両方を書いておきましょう。

同じファイルは、このサイトのリポジトリの[examples/testing](https://github.com/atinfinity/terraform-intro/tree/main/examples/testing)にもあります。

## ステップ3：実行する { #run }

`tests` の中ではなく、`main.tf` のあるフォルダで実行します。

```bash
cd ~/tf-testing
terraform init
terraform test
```

代役を使う場合も、引数の種類などを知るために、`init` でGoogle Cloudのプロバイダをダウンロードします。少し時間がかかることがあります。

```text
tests/bucket.tftest.hcl... in progress
  run "dev_bucket"... pass
  run "prod_keeps_old_versions"... pass
  run "reject_unknown_env"... pass
tests/bucket.tftest.hcl... tearing down
tests/bucket.tftest.hcl... pass

Success! 3 passed, 0 failed.
```

`3 passed, 0 failed` と出れば成功です。`Success!` だけでなく、**件数も見てください**。テストのファイルが見つからないときも、`Success! 0 passed, 0 failed.` と出るからです。`tearing down` は後片付けという意味ですが、今回は何も作っていません。`terraform.tfstate` もできません。

## ステップ4：わざと失敗させる { #fail }

テストが本当に間違いを見つけるか、確かめてみましょう。`main.tf` の `versioning` を、いつも無効になるように書き換えます。

```hcl
  versioning {
    enabled = false
  }
```

```bash
terraform validate
terraform test
```

`validate` は `Success!` になります。文法は正しいからです。一方、`terraform test` は失敗します（下は一部です）。

```text
  run "prod_keeps_old_versions"... fail

Error: Test assertion failed

  on tests/bucket.tftest.hcl line 31, in run "prod_keeps_old_versions":
  31:     condition     = google_storage_bucket.app.versioning[0].enabled
    ├────────────────
    │ google_storage_bucket.app.versioning[0].enabled is false

本番なのに、バージョニングが無効です。
...
Failure! 2 passed, 1 failed.
```

どのテストの、どの条件が、どんな値で失敗したかがわかります。最後の文は、自分で書いた `error_message` です。

元に戻して、もう一度実行します。

```hcl
  versioning {
    enabled = var.env == "prod" # 本番だけ、前の版を残す
  }
```

```bash
terraform test
```

`Success! 3 passed, 0 failed.` に戻れば完了です。

## 代役ではわからないこと { #limits }

代役は、Google Cloudに問い合わせません。テストに通っても、本物で必ず成功するとは限りません。

| 確かめられる | 確かめられない |
| --- | --- |
| 変数から組み立てた名前やラベル | バケット名がほかの人と重なっていないか |
| `env` などの条件による切り替え | 権限が足りるか、APIが有効か |
| `validation` が間違った値を止めるか | 値がGoogle Cloudで使えるか（存在しないリージョン名など） |
| 公開を防ぐ設定が付いているか | 作ったあとに決まる本当の値（URLやIPアドレス） |

反映する前に、`terraform plan` で本物との差分を見る手順は、これまでどおり必要です。

## GitHub Actionsで自動で実行する { #ci }

プルリクエストのたびにテストを動かすと、ルールを壊す変更にマージ前に気づけます。代役を使うテストは認証がいらないので、設定は短く済みます。`main.tf` がリポジトリの一番上にある場合の例です。`.github/workflows/terraform-test.yml` として保存します。

```yaml
name: Terraform test

on:
  pull_request:
    branches: [main]

permissions:
  contents: read

jobs:
  test:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v7
        with:
          persist-credentials: false
      - uses: hashicorp/setup-terraform@v4
        with:
          terraform_version: "~> 1.17"
      - run: terraform init -backend=false -input=false
      - run: terraform test
```

`-backend=false` は、状態ファイルの置き場所に接続しない指定です。このサイトのリポジトリでも、同じ方法で `examples/testing` のテストを動かしています。`plan` や `apply` まで自動にする方法は、[CI/CDでplanとapply](tutorial-cicd.md)で説明します。

Gitに入れる前に、[状態ファイル](state.md#rules)のページにある `.gitignore` を置いてください。`init` でできる `.terraform/` には大きなプロバイダ本体が入っているので、Gitに入れません。

## 片付ける { #cleanup }

クラウドには何も作っていないので、`terraform destroy` はいりません。フォルダがいらなければ、中身を確かめてから消してください。

## よくあるつまずき { #troubleshooting }

| 症状 | よくある原因 | 対処 |
| --- | --- | --- |
| `unknown provider` | `init` をしていない、または `tests` の中で実行した | `main.tf` のあるフォルダで `terraform init` を実行し、同じ場所でテストする |
| `No value for required variable` | `variables` に、必要な変数がない | テストのファイルに値を書く |
| `Unknown condition value` | `url` のように、作るまで決まらない値を `command = plan` で確かめようとした | その値を条件から外し、コードに書いた値を確かめる |
| `could not find default credentials` | `mock_provider` がなく、本物のプロバイダを使おうとした | テストのファイルに `mock_provider "google" {}` を書く |
| `Success! 0 passed, 0 failed.` と出る | テストのファイルが見つからない | `tests` フォルダの中にあり、名前が `.tftest.hcl` で終わっているか確かめる |

次は、[CI/CDでplanとapply](tutorial-cicd.md)に進みましょう。こちらは課金の設定が必要で、[インストールと準備](setup.md)と[状態ファイル](state.md)を済ませていることが前提です。
