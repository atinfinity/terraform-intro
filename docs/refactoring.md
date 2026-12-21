# 既存リソースの取り込みと名前変更

コンソールや `gcloud` で作ったものも、あとからTerraformの管理に入れられます。コードの中での名前を変えたり、実物を残したまま管理から外したりもできます。

このページでは、手で作ったバケットを使って順に試します。[最初のバケットを作る](tutorial-first-bucket.md)チュートリアルと[状態ファイル](state.md)を先に読んでおいてください。所要時間は30〜40分程度です。課金の設定をせずに `import` ブロックだけを練習したいときは、[importブロックを課金なしで試す](import-local.md)を見てください。

<figure markdown="span">
  ![import、moved、removedの3つのブロックの比較。importは記録を増やし、movedは記録の名前を書き換え、removedは記録を消す。どれも実物は変わらない](images/refactoring-blocks.png){ .diagram }
  <figcaption>removedは、destroy = false を付けた場合。付けないと実物も消える</figcaption>
</figure>

| 書き方 | できること | 必要なTerraform |
| --- | --- | --- |
| `import` ブロック | すでにある実物を、管理に入れる | 1.5以降 |
| `moved` ブロック | 作り直さずに、コードの中での名前を変える | 1.1以降 |
| `removed` ブロック | 実物を消さずに、管理から外す | 1.7以降 |
| `lifecycle` ブロック | 削除を止める、特定の差分を無視する | 1.0以降のすべて |

!!! note "料金"

    作るのは、us-central1のバケット1つと、とても小さなファイル2つだけです。Cloud Storageの無料枠をほかで使い切っていなければ、無料枠に収まります。最後に必ず片付けましょう。

## 1. 手でバケットを作る { #create }

Cloud Shellを開き直した場合は、先に[プロジェクトの設定](setup.md#gcloud)をやり直してください。フォルダを作り、変数を用意します。

```bash
mkdir -p ~/tf-refactoring && cd ~/tf-refactoring
export TF_VAR_project_id=$(gcloud config get project)
BUCKET="${TF_VAR_project_id:?プロジェクトIDが空です}-tf-import"
echo "$BUCKET"
```

`自分のプロジェクトID-tf-import` と出ることを確かめます。違う名前やエラーが出たら、プロジェクトの設定からやり直してください。

```bash
gcloud storage buckets create "gs://${BUCKET:?BUCKETが空です}" \
  --location=us-central1 \
  --uniform-bucket-level-access \
  --public-access-prevention
```

このバケットは、まだどの状態ファイルにも記録がありません。Terraformは、このバケットのことを知らない状態です。

## 2. importブロックでコードを作らせる { #import }

次の内容を `main.tf` に保存します。

```hcl
terraform {
  required_version = ">= 1.7" # removed ブロックに必要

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

provider "google" {
  project = var.project_id
  region  = "us-central1"
}
```

次に、`import.tf` を作ります。

```hcl
import {
  to = google_storage_bucket.docs
  id = "${var.project_id}/${var.project_id}-tf-import"
}
```

| 引数 | 意味 |
| --- | --- |
| `to` | コードの中での名前（リソースの種類と名前） |
| `id` | どの実物を取り込むか。`google_storage_bucket` では `プロジェクトID/バケット名` か `バケット名` |

`id` の書き方は、リソースの種類ごとに違います。[プロバイダの公式ドキュメント](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/storage_bucket#import)で、各リソースのページの最後にある「Import」を見て調べます。取り込みに対応していないリソースもあります。

`resource` ブロックはまだ書いていません。`-generate-config-out` を付けて `plan` を実行すると、実物の設定をもとに、Terraformが下書きを作ります。

```bash
terraform init
terraform plan -generate-config-out=generated.tf
```

最後に `Plan: 1 to import, 0 to add, 0 to change, 0 to destroy.` と出れば、下書きの `generated.tf` ができています。この時点では、状態ファイルにはまだ記録されていません。

!!! note "下書きを作る機能は、まだ実験的"

    `Config generation is experimental` という警告が出ます。下書きの形は変わることがあり、そのままでは `plan` がエラーになる場合もあります。エラーのときも下書きは残るので、直して使います。

    `generated.tf` が残ったまま同じコマンドをもう一度実行すると、`Target generated file already exists` で止まります。下書きから作り直したいときは、先に `generated.tf` を消します。

## 3. 下書きを整える { #tidy }

`generated.tf` には、おおよそ次のような内容が入ります。初期値のままの設定も、すべて書き出されます。

```text
resource "google_storage_bucket" "docs" {
  force_destroy               = false
  labels                      = {}
  location                    = "US-CENTRAL1"
  name                        = "my-project-tf-import"
  project                     = "my-project"
  public_access_prevention    = "enforced"
  storage_class               = "STANDARD"
  uniform_bucket_level_access = true
  ...
}
```

これを、自分で書いたコードのように整えます。

| 下書きの内容 | どうするか |
| --- | --- |
| 必須の設定、守りたい設定（`location`、`public_access_prevention` など） | 残す |
| 初期値と同じ設定（`storage_class`、`force_destroy` など） | 消す |
| 直接書かれたプロジェクトID | 変数に置き換える。`project` は `provider` と同じなので消す |

次の内容を、`main.tf` の最後に足します。

```hcl
resource "google_storage_bucket" "docs" {
  name     = "${var.project_id}-tf-import"
  location = "US-CENTRAL1"

  uniform_bucket_level_access = true
  public_access_prevention    = "enforced"
}
```

同じリソースを2か所に書くとエラーになるので、下書きを消します。そのあと、もう一度 `plan` を実行します。今度は `-generate-config-out` を付けません。

```bash
rm -f generated.tf
terraform fmt
terraform plan
```

次のように、**`change` も `destroy` も0**なら、コードと実物が合っています。

```text
Plan: 1 to import, 0 to add, 0 to change, 0 to destroy.
```

`~` で始まる行が出たら、そこがコードと実物の違いです。たいていは、コードを実物に合わせます。変えたい設定があっても、まず差分なしで取り込みましょう。

!!! danger "取り込みで -/+ が出たら、applyしない"

    `location` のような作り直しになる引数が実物と違うと、`must be replaced` と `Warning: this will destroy the imported resource` が出ます。そのまま進めると、**取り込んだ実物を消して作り直そうとします**。必ずコードのほうを直してください。

差分がなければ、取り込みます。

```bash
terraform apply
terraform state list   # google_storage_bucket.docs と出ればよい
```

`Resources: 1 imported, 0 added, 0 changed, 0 destroyed.` と出れば成功です。もう一度 `plan` を実行すると、`No changes.` になります。

`import` ブロックの役目はここまでです。残しておいても、取り込みはくり返されません。消しても、バケットは管理されたままです。

!!! note "ラベルは下書きに入らない"

    Google Cloudプロバイダの `labels` は、コードに書いたラベルだけを管理します。実物にラベルが付いていても、下書きでは空になります。取り込んだあとで、管理したいラベルをコードに書きましょう。

## 4. movedで名前を変える { #moved }

Cloud Shellを開き直した場合は、[プロジェクトの設定](setup.md#gcloud)をやり直し、次を実行してから続けてください。ステップ5と6でも同じです。

```bash
cd ~/tf-refactoring
export TF_VAR_project_id=$(gcloud config get project)
BUCKET="${TF_VAR_project_id:?プロジェクトIDが空です}-tf-import"
echo "$BUCKET"
```

このあとの `plan` で、バケットに `-/+`（作り直し）が出たら、プロジェクトIDが違っています。`apply` せずに、変数を確かめてください。

コードの中での名前を変えると、どうなるでしょうか。バケットに置くファイルを2つ、`main.tf` の最後に足して試します。

```hcl
resource "google_storage_bucket_object" "file" {
  name    = "guide.txt"
  bucket  = google_storage_bucket.docs.name
  content = "使い方のメモ"
}

resource "google_storage_bucket_object" "notes" {
  name    = "notes.txt"
  bucket  = google_storage_bucket.docs.name
  content = "残しておくメモ"
}
```

`terraform apply` で作ります。`2 to add` だけが出ることを確かめて、`yes` と答えます。

次に、`file` という名前を `guide` に変えます。`main.tf` の1行を書き換えます。

```hcl
resource "google_storage_bucket_object" "guide" {
```

ここでは `terraform plan` だけを実行します。**`apply` はしないでください。**

```text
Plan: 1 to add, 0 to change, 1 to destroy.
```

名前を変えただけなのに、削除と作成になりました。Terraformはリソースを名前で覚えているので、「`file` がなくなり、`guide` が増えた」と判断します。データベースなどで同じことをすると、データを失うおそれがあります。

<figure markdown="span">
  ![movedブロックの有無の比較。ない場合はfileの実物を消してguideを新しく作り、ある場合は状態ファイルの中の名前だけをguideに変える](images/refactoring-moved.png){ .diagram }
  <figcaption>同じ名前変更でも、movedがあれば実物に触れない</figcaption>
</figure>

名前が変わったことを、`moved` ブロックで伝えます。`moved.tf` を作ります。

```hcl
moved {
  from = google_storage_bucket_object.file
  to   = google_storage_bucket_object.guide
}
```

もう一度 `terraform plan` を実行します。

```text
  # google_storage_bucket_object.file has moved to google_storage_bucket_object.guide
  ...

Plan: 0 to add, 0 to change, 0 to destroy.
```

作成も削除も0です。`terraform apply` で反映します。このとき変わるのは、状態ファイルの中の名前だけです。

!!! note "movedブロックは、いつ消してよいか"

    同じコードを使うすべての環境で `apply` が済むまでは、残しておきます。先に消すと、まだ反映していない環境では、削除と作成になります。

## 5. removedで管理から外す { #removed }

`notes.txt` は残したまま、Terraformの管理から外します。コードから `resource` ブロックを消すだけだと、Terraformは**実物も消そうとします**。

`main.tf` から `google_storage_bucket_object.notes` のブロックを消し、代わりに `removed.tf` を作ります。

```hcl
removed {
  from = google_storage_bucket_object.notes

  lifecycle {
    destroy = false # 実物は消さず、管理だけをやめる
  }
}
```

`destroy = false` を忘れないでください。省略すると `true` として扱われ、実物も消えます。

`terraform plan` で、`will no longer be managed by Terraform, but will not be destroyed` と出て、`0 to destroy` であることを確かめます。`Some objects will no longer be managed by Terraform` という警告も出ますが、今回はそのとおりなので問題ありません。そのあと `terraform apply` で反映します。

```bash
terraform state list                                # notes は出ない
gcloud storage ls "gs://${BUCKET:?BUCKETが空です}/"  # notes.txt は残っている
```

これ以降、`terraform destroy` でも `notes.txt` は消えません。**片付けも自分で行う**ことになります。

## 6. lifecycleで変更の扱いを変える { #lifecycle }

`lifecycle` は、リソースごとに変更の扱い方を決めるブロックです。先に、バケットにラベルを付けます。`main.tf` の `google_storage_bucket` ブロックで、`public_access_prevention` の行の下に次を足し、`terraform apply` で反映します。

```hcl
  labels = {
    owner = "docs-team"
  }
```

反映したら、そのすぐ下に `lifecycle` を足します。

```hcl
  lifecycle {
    prevent_destroy = true # 片付けるときは、この行を消す
    ignore_changes  = [labels]
  }
```

### 削除を止める：prevent_destroy { #prevent-destroy }

`prevent_destroy = true` を付けると、そのリソースを消す計画や作り直す計画が、エラーになります。試してみます。

```bash
terraform destroy
```

`Instance cannot be destroyed` と出て、何も消さずに止まります。止まらずに `Enter a value:` と聞かれた場合は、`no` と答えて、書いた場所を見直してください。

ただし、守れる範囲は限られています。

| 操作 | 止まるか |
| --- | --- |
| `terraform destroy`、作り直しになる変更 | 止まる |
| `resource` ブロックごと消す、`moved` なしで名前を変える | **止まらない**。`prevent_destroy` の行もコードから消えるため |
| コンソールや `gcloud` で消す | **止まらない** |
| バケットの中のファイルを消す | **止まらない** |

!!! tip "ブロックごと消しても止めたいとき"

    バケットなどでは、`deletion_policy = "PREVENT"` も使えます。`apply` で状態ファイルに記録されるので、`resource` ブロックごと消した場合も、`apply` がエラーで止まります。Terraformの外からの削除は止められません。

### 差分を無視する：ignore_changes { #ignore-changes }

ほかのツールや担当者が変える項目は、Terraformが元に戻さないように、`ignore_changes` で外せます。ラベルを手で変えてみます。

```bash
gcloud storage buckets update "gs://${BUCKET:?BUCKETが空です}" \
  --update-labels=owner=ops-team

terraform plan
```

`ignore_changes` がなければ、`docs-team` に戻す差分が出るところです。今回は `No changes.` と出ます。

ただし、次の点に注意します。

- **コードを変えても反映されない。** `labels` をコードで書き換えても、すでにあるバケットには届きません。
- **変更や削除を防ぐものではない。** 実物が変わっても、Terraformが知らせなくなるだけです。別の仕組みに任せると決めた項目だけに使いましょう。

ここまで終えた形のコードは、[examples/refactoring](https://github.com/atinfinity/terraform-intro/tree/main/examples/refactoring)にあります。途中で書き換えた `file` と `notes` のブロックは入っていません。

## 7. 片付ける { #cleanup }

管理から外した `notes.txt` がバケットに残っています。中身のあるバケットは初期設定では消せないため、**先に `notes.txt` を自分で消します**。

Cloud Shellを開き直した場合は、先に[プロジェクトの設定](setup.md#gcloud)をやり直してください。変数も設定し直します。

```bash
cd ~/tf-refactoring
export TF_VAR_project_id=$(gcloud config get project)
BUCKET="${TF_VAR_project_id:?プロジェクトIDが空です}-tf-import"
echo "gs://${BUCKET}/notes.txt"
```

`gs://自分のプロジェクトID-tf-import/notes.txt` と出ることを確かめてから、消します。変数が空のときは、`:?` の働きでエラーになって止まります。

```bash
gcloud storage rm "gs://${BUCKET:?BUCKETが空です}/notes.txt"
```

ステップ5より前でやめた場合は、`notes.txt` がなくてエラーになるか、次の `destroy` で消える数が変わります。そのまま進めてかまいません。

次に、`main.tf` から `prevent_destroy = true` の行を消して、保存します。この行を消すだけなら、先に `apply` する必要はありません。

```bash
terraform destroy
```

消えるのが、バケットと `guide.txt` の2つだけであることを確かめて、`yes` と答えます。`Destroy complete! Resources: 2 destroyed.` と出たら、残っていないことを確かめます。

```bash
gcloud storage ls   # PROJECT_ID-tf-import がなければよい
```

消したバケットやファイルは、初期設定では7日間、復元できる形で残ります。その間も保存の対象ですが、今回の大きさなら料金はほぼかかりません。

最後まで片付いたら、`~/tf-refactoring` フォルダは消してかまいません。

!!! note "取り込む前にやめる場合"

    手順3の `apply` より前なら、Terraformはバケットを知らないので、`terraform destroy` では消えません。`BUCKET` を設定し直し、`echo "$BUCKET"` で名前を確かめてから、`gcloud storage buckets delete "gs://${BUCKET:?BUCKETが空です}"` で消します。このコマンドは、空のバケットだけを消します。

## よくあるつまずき { #troubleshooting }

| 症状 | よくある原因 | 対処 |
| --- | --- | --- |
| `Cannot import non-existent remote object` | `id` の書き間違い、または別のプロジェクトを指している | `echo $TF_VAR_project_id` と `gcloud storage ls` で、名前を確かめる |
| `Configuration for import target does not exist` | `to` に書いたリソースがコードにない | `resource` ブロックを書くか、`-generate-config-out` を付ける。取り込んだあとに名前を変えたなら、`import` ブロックを消すか、`to` も直す |
| `Removed resource still exists` | `removed` に書いたリソースのブロックが、コードに残っている | `resource` ブロックを消す |
| `Instance cannot be destroyed` | `prevent_destroy = true` が付いている | 本当に消してよいか確かめてから、その行を消す |
| `destroy` で、`force_destroy` を `true` にしていないので消せない、というエラーが出る | バケットに、管理から外したファイルなどが残っている | 必要なファイルがないか確かめ、`gcloud storage rm` で消してからやり直す |

コードをまとめて使い回す[モジュール](modules.md)や、開発用と本番用の[環境の分け方](environments.md)も読んでみてください。名前や置き場所を変えるときに、`moved` が役立ちます。
