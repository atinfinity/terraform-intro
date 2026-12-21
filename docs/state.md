# 状態ファイル

`terraform apply` を実行すると、フォルダに `terraform.tfstate` というファイルができます。Terraformが**自分の作ったものを覚えておくための記録**で、**状態ファイル**（ステート）と呼びます。

## 何のためにあるのか { #role }

コードには `google_storage_bucket.first` と書いてあっても、それが実際のどのバケットなのかは、コードだけではわかりません。状態ファイルが、コードと実物を結び付けています。

<figure markdown="span">
  ![terraform planが、コード・状態ファイル・Google Cloud上の実物の3つを見比べ、手で変えたラベルをコードの値に戻す差分を出す図](images/state.png){ .diagram }
  <figcaption>手でラベルを変えた場合。planは3つを見比べて、差分を出す</figcaption>
</figure>

状態ファイルをなくすと、Terraformは作ったものを「知らないもの」として扱います。`plan` では新しく作ろうとし、`destroy` でも消せません。

中身を見るときは、ファイルを直接開かずにコマンドを使います。

```bash
terraform state list                              # 記録されているものの一覧
terraform state show google_storage_bucket.first  # 1つをくわしく見る
```

## 守ること { #rules }

| 守ること | 理由 |
| --- | --- |
| **Gitに入れない** | パスワードなどの秘密の値が、読める形で書かれることがある |
| **手で書き換えない、消さない** | 実物との結び付きが壊れる |
| **チームでは共有の場所に置く** | 各自の手元にあると、記録がばらばらになる |
| **見られる人を絞る** | 状態ファイルを読める人は、中の秘密の値も読める |

Gitで管理するフォルダには、次の `.gitignore` を置きます。

```text
.terraform/
*.tfstate
*.tfstate.*
*.tfvars
```

`*.tfvars` には秘密の値を書くことがあるため、ここでは入れない設定にしています。秘密の値を書かないと決めたファイルなら、Gitに入れてもかまいません。

## Cloud Storageに置く { #remote }

チームで使うときや、Cloud Shellと手元のPCの両方で作業するときは、状態ファイルをCloud Storageのバケットに置きます。置き場所の設定を**バックエンド**と呼びます。手元に置く場合と比べて、次の利点があります。

- 全員が同じ記録を見る
- 誰かが `apply` している間は**ロック**がかかり、同時に変更されない
- バケットの**バージョニング**を有効にすると、前の状態に戻せる

ここからは、[最初のバケットを作る](tutorial-first-bucket.md)チュートリアルのフォルダを使って試します。

### 1. 状態ファイル用のバケットを作る { #state-bucket }

このバケットは、Terraformの外で作ります。状態ファイルの置き場所は、Terraformを使う前に必要だからです。

```bash
cd ~/tf-first
export TF_VAR_project_id=$(gcloud config get project)
STATE_BUCKET="${TF_VAR_project_id}-tfstate"
echo "$STATE_BUCKET"
```

`自分のプロジェクトID-tfstate` と出ることを確かめます。`-tfstate` だけ、または別のプロジェクトIDが出たら、[プロジェクトの設定](setup.md#gcloud)からやり直してください。

```bash
# インターネットに公開できない設定で作る
gcloud storage buckets create "gs://${STATE_BUCKET}" \
  --location=us-central1 \
  --uniform-bucket-level-access \
  --public-access-prevention

# 前の状態に戻せるように、バージョニングを有効にする
gcloud storage buckets update "gs://${STATE_BUCKET}" --versioning
```

### 2. 移すための状態を用意する { #local-state }

チュートリアルで片付けたあとなら、もう一度作ります。

```bash
terraform apply
```

### 3. バックエンドを書いて、移す { #migrate }

`main.tf` の `terraform` ブロックの中、`required_providers` ブロックの下に、次を足します。

```hcl
  backend "gcs" {
    prefix = "first-bucket"
  }
```

`backend` の中では変数を使えません。バケット名は、`init` のときに渡します。

```bash
terraform init -migrate-state -backend-config="bucket=${STATE_BUCKET}"
```

今の状態ファイルをコピーしてよいか聞かれたら、`yes` と答えます。移せたことを確かめます。

```bash
gcloud storage ls "gs://${STATE_BUCKET}/first-bucket/"  # default.tfstate があればよい
terraform plan                                          # No changes. と出ればよい
```

`No changes.` を確かめたら、手元に残った `terraform.tfstate` と `terraform.tfstate.backup` は消してかまいません。

```bash
rm -f terraform.tfstate terraform.tfstate.backup
```

書き足したあとのコードは、[examples/remote-state](https://github.com/atinfinity/terraform-intro/tree/main/examples/remote-state)にあります。

!!! note "2台目の環境で使うとき"

    別のPCなどでは、同じコードを用意して、`terraform init -backend-config="bucket=バケット名"` を実行します。状態はすでにバケットにあるので、`-migrate-state` は付けません。同じフォルダで `init` をやり直すときは、`-backend-config` も省略できます。

!!! note "prefixは構成ごとに変える"

    1つのバケットに、複数の構成の状態ファイルを置けます。そのときは `prefix` を構成ごとに変えます。同じ `prefix` を使うと、別の構成の記録を上書きしたり、リソースを消そうとしたりします。

### 4. 片付ける { #cleanup }

**順番が大切です。** 先にTerraformで作ったものを消し、最後に状態ファイルのバケットを消します。

まず、Terraformで作ったものを消します。Cloud Shellを開き直した場合は、先に[プロジェクトの設定](setup.md#gcloud)をやり直してください。変数も、ここで設定し直します。

```bash
cd ~/tf-first
export TF_VAR_project_id=$(gcloud config get project)
STATE_BUCKET="${TF_VAR_project_id}-tfstate"

terraform destroy
```

`Destroy complete!` と出たら、次に消すバケットの名前を確かめます。

```bash
echo "gs://${STATE_BUCKET}"
```

!!! danger "名前を確かめるまで、先に進まない"

    `gs://自分のプロジェクトID-tfstate` と出ることを確かめます。`gs://` だけのまま削除のコマンドを実行すると、**プロジェクトのすべてのバケットが消える**おそれがあります。違う名前が出たら、プロジェクトの設定からやり直します。

名前が正しければ、状態ファイル用のバケットを中身ごと消します。変数が空のときは、`:?` の働きでエラーになって止まります。

```bash
gcloud storage rm --recursive "gs://${STATE_BUCKET:?STATE_BUCKETが空です}"
```

最後に、残っていないことを確かめます。

```bash
gcloud storage ls
```

### 5. 手元に置く形に戻す { #back-to-local }

もう一度、最初のバケットを作るチュートリアルを試すなら、片付けたあとに、`main.tf` から `backend "gcs"` のブロックを消し、`rm -rf .terraform` を実行してから `terraform init` します。

## よくあるつまずき { #troubleshooting }

| 症状 | よくある原因 | 対処 |
| --- | --- | --- |
| `Backend initialization required` | `backend` を書き換えたあと、`init` していない | 状態を移すなら `terraform init -migrate-state` を、バケット名も付けて実行する |
| `init` で `bucket` の入力を求められる | `-backend-config` を付けていない | バケット名を入力するか、付けて実行し直す |
| `Error 403` で状態ファイルを読めない | バケットに対する権限がない | そのバケットに「Storage オブジェクト管理者」（`roles/storage.objectAdmin`）を付けてもらう。反映には数分かかることがある |
| `Error acquiring the state lock` | ほかの人や別のターミナルが実行中 | 終わるのを待つ。誰も実行していないと確かめられたときだけ、`terraform force-unlock ロックのID` で外す。IDはエラーに表示される |

ここまでで、入門の一周は終わりです。次は、[VPCとVMを作る](tutorial-vpc-vm.md)で、複数のリソースをつなげてみましょう。言葉の意味を見直したいときは[用語集](glossary.md)を、さらに調べたいときは[参考リンク](references.md)を見てください。
