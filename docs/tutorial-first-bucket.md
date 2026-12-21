# チュートリアル：最初のバケットを作る

Terraformで、Cloud Storageの**バケット**（ファイルの入れ物）を1つ作り、小さなファイルを1つ置きます。そのあと設定を変え、最後にまとめて片付けます。所要時間は20〜30分程度です。

| 作るもの | 名前 | 補足 |
| --- | --- | --- |
| バケット | `PROJECT_ID-tf-first` | us-central1（無料枠の対象リージョン）。インターネットには公開しない |
| ファイル（オブジェクト） | `hello.txt` | 1行だけのテキスト |

!!! note "料金"

    Cloud Storageの無料枠は、us-central1などの対象リージョンで、Standardストレージが月5GBまでです。操作の回数にも無料枠があります。ほかで使い切っていなければ、このチュートリアルは無料枠に収まります。

[インストールと準備](setup.md)がまだなら、先に済ませてください。

## ステップ1：ファイルを用意する { #files }

Terraformは、**1つのフォルダにある `.tf` ファイル**をまとめて読み込みます。専用のフォルダを作ります。

```bash
mkdir -p ~/tf-first && cd ~/tf-first
echo "Hello, Terraform!" > hello.txt
```

次の内容を `main.tf` という名前で保存します。Cloud Shellなら、`nano main.tf` で開いて貼り付け、Ctrl+O → Enter → Ctrl+X で保存できます。

```hcl
# ---- Terraform本体とプロバイダのバージョン ----
terraform {
  required_version = ">= 1.0"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 8.0" # 8.x の最新を使い、9.0 には上げない
    }
  }
}

# ---- 入力：プロジェクトIDは変数で受け取る ----
variable "project_id" {
  description = "リソースを作るプロジェクトのID"
  type        = string
}

# ---- どのプロジェクト・リージョンを操作するか ----
provider "google" {
  project = var.project_id
  region  = "us-central1"
}

# ---- リソース1：バケット ----
resource "google_storage_bucket" "first" {
  name     = "${var.project_id}-tf-first" # バケット名は世界で一意にする
  location = "US-CENTRAL1"

  uniform_bucket_level_access = true
  public_access_prevention    = "enforced"
}

# ---- リソース2：バケットに置くファイル ----
resource "google_storage_bucket_object" "hello" {
  name   = "hello.txt"
  bucket = google_storage_bucket.first.name
  source = "${path.module}/hello.txt"
}

# ---- 出力：作ったあとに知りたい値 ----
output "bucket_url" {
  description = "作ったバケットのURL"
  value       = google_storage_bucket.first.url
}
```

同じファイルは、このサイトのリポジトリの[examples/first-bucket](https://github.com/atinfinity/terraform-intro/tree/main/examples/first-bucket)にもあります。

| ブロック | 意味 |
| --- | --- |
| `terraform` | 使うTerraform本体とプロバイダのバージョン |
| `variable` | 外から受け取る値。プロジェクトIDをコードに直接書かずに済む |
| `provider` | 操作するプロジェクトとリージョン |
| `resource` | 作るもの。1つのブロックが1つのリソースになる |
| `output` | 作ったあとに表示する値 |

`hello` の `bucket = google_storage_bucket.first.name` に注目してください。名前を直接書かず、バケットのブロックを**参照**しています。この参照から、Terraformは「先にバケット、次にファイル」という順番を判断します。書き方のくわしい説明は、[HCLの基本](hcl.md)にあります。

## ステップ2：init で準備する { #init }

```bash
terraform init
```

`Terraform has been successfully initialized!` と出れば成功です。Google Cloud用のプロバイダがダウンロードされ、フォルダに次の2つが増えます。

| できるもの | 中身 | Gitに入れるか |
| --- | --- | --- |
| `.terraform/` | プロバイダ本体 | 入れない（`init` で作り直せる） |
| `.terraform.lock.hcl` | 選ばれたプロバイダのバージョン | 入れる（ほかの人も同じバージョンを使うため） |

書式と文法も確かめておきます。

```bash
terraform fmt       # 書式を標準の形にそろえる
terraform validate  # 文法を確かめる
```

`Success! The configuration is valid.` と出れば、文法に問題はありません。

## ステップ3：plan で差分を見る { #plan }

プロジェクトIDを変数に渡します。`TF_VAR_` で始まる環境変数は、同じ名前の変数の値になります。

```bash
export TF_VAR_project_id=$(gcloud config get project)
echo $TF_VAR_project_id   # 自分のプロジェクトIDが出ることを確かめる

terraform plan
```

`echo` で何も出ない、または別のプロジェクトIDが出たら、[プロジェクトの設定](setup.md#gcloud)からやり直してください。

作られるものが `+` 付きで並び、最後にまとめが出ます。まだ何も作られていません。

```text
Plan: 2 to add, 0 to change, 0 to destroy.
```

| 記号 | 意味 |
| --- | --- |
| `+` | 新しく作る |
| `~` | 今あるものを変更する |
| `-` | 消す |
| `-/+` | **一度消して、作り直す** |

`(known after apply)` は、作ってみるまで決まらない値です。

## ステップ4：apply で作る { #apply }

```bash
terraform apply
```

同じ差分がもう一度表示され、`Enter a value:` と聞かれます。内容を確かめて `yes` と入力します。

```text
Apply complete! Resources: 2 added, 0 changed, 0 destroyed.

Outputs:

bucket_url = "gs://my-project-tf-first"
```

置いたファイルの中身を、`gcloud` で確かめます。

```bash
# -raw を付けると、引用符なしで値だけが出る
gcloud storage cat "$(terraform output -raw bucket_url)/hello.txt"
```

`Hello, Terraform!` と出れば成功です。もう一度 `terraform plan` を実行すると、`No changes.` と表示されます。コードと実物が同じなら、Terraformは何もしません。

## ステップ5：コードを変えて反映する { #change }

バケットにラベル（分類用の札）を付けます。`main.tf` の `google_storage_bucket` ブロックで、`location` の行の下に次を足します。

```hcl
  labels = {
    env = "tutorial"
  }
```

```bash
terraform plan
```

今度は `~` が付き、`Plan: 0 to add, 1 to change, 0 to destroy.` と出ます。バケットを残したまま、ラベルだけを変えるという意味です。`terraform apply` で反映します。

!!! warning "-/+ が出たら、いったん止まる"

    変更の内容によっては、作り直しになります。たとえばバケットの `location` を書き換えると、`-/+` と `forces replacement` が表示されます。作り直しでは、元のリソースにあった**データが失われることがあります**（中身のあるバケットは、初期設定ではエラーで止まります）。`yes` と答える前に、`-` や `-/+` がないかを必ず見てください。

## ステップ6：手で変えて、ずれを見る { #drift }

Terraformで作ったものを、別の方法で変えるとどうなるでしょうか。ラベルを `gcloud` で書き換えます。

```bash
gcloud storage buckets update "$(terraform output -raw bucket_url)" \
  --update-labels=env=manual

terraform plan
```

`"manual" -> "tutorial"` という差分が出ます。このように、コードと実物がずれた状態を**ドリフト**と呼びます。`terraform apply` を実行すると、コードに書いた `tutorial` に戻ります。

手で変えた設定は、次の `apply` で打ち消されます。Terraformで管理すると決めたものは、コードのほうを直しましょう。

## ステップ7：destroy で片付ける { #cleanup }

```bash
terraform destroy
```

消えるものが `-` 付きで表示されます。今回作った2つだけであることを確かめて、`yes` と入力します。

```text
Destroy complete! Resources: 2 destroyed.
```

バケットが残っていないことを確かめます。

```bash
gcloud storage ls   # PROJECT_ID-tf-first がなければよい
```

!!! danger "destroyの前にフォルダを消さない"

    フォルダには、Terraformが作ったものの記録（`terraform.tfstate`）が入っています。先に消すと、`terraform destroy` では片付けられなくなります。その場合は、`gcloud storage rm --recursive gs://PROJECT_ID-tf-first` で、バケットを中身ごと消します。名前をよく確かめてから実行してください。

フォルダは[状態ファイル](state.md#remote)のページでも使うので、残しておいてかまいません。

## よくあるつまずき { #troubleshooting }

| 症状 | よくある原因 | 対処 |
| --- | --- | --- |
| `var.project_id` の入力を求められる | `TF_VAR_project_id` が未設定。Cloud Shellを開き直すと消える | [プロジェクトの設定](setup.md#gcloud)を確かめてから、ステップ3の `export` をもう一度実行する |
| `could not find default credentials` | 手元のPCで、Terraform用の認証をしていない | `gcloud auth application-default login` を実行する（[準備](setup.md#auth)） |
| `Error 403` で権限がないと出る | 別のプロジェクトを指している、またはロールが足りない | `echo $TF_VAR_project_id` で確かめる。合っていれば、プロジェクトの管理者にロールを頼む |
| `Error 403` で課金について出る | プロジェクトの課金が無効 | コンソールの「お支払い」で、請求先アカウントを結び付ける |
| `Error 409` で作れない | 同じ名前のバケットがすでにある | `name` の `tf-first` を別の文字に変える |
| `destroy` がバケットで失敗する | 手で置いたファイルなどが、バケットに残っている | 必要なファイルがないか確かめ、`gcloud storage rm` で消してからやり直す |
| `init` でバックエンドのエラーが出る | [状態ファイル](state.md#remote)のページで足した `backend "gcs"` が残っている | [元に戻す手順](state.md#back-to-local)を行う |
| `Error acquiring the state lock` | 別のターミナルで `terraform` が動いている | 先の処理が終わるのを待つ |

次は、使ったコードの書き方を[HCLの基本](hcl.md)で整理しましょう。
