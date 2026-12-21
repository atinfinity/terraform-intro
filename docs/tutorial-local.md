# チュートリアル：課金なしで試す

クラウドを使わず、手元に小さなファイルを1つ作って、Terraformの流れを一周します。Google Cloudのプロジェクトも、課金の設定も、認証もいりません。所要時間は10〜15分程度です。

| 作るもの | リソースの種類 | 補足 |
| --- | --- | --- |
| ランダムな名前 | `random_pet` | `native-pup` のような、英単語を2つつなげた名前 |
| ファイル | `local_file` | `hello.txt`。上の名前を使ったあいさつが入る |

ファイルを作るだけなら、普段はTerraformを使いません。ここでは、クラウドでも同じになる**操作の流れ**を練習します。

## ステップ0：Terraformを入れる { #install }

[インストールと準備](setup.md#install)の「2. Terraformを入れる」だけを済ませます。プロジェクトの用意やgcloudの設定は、まだいりません。Cloud Shellを使う場合も、課金の設定はいりません。Googleアカウントでログインし、確認画面が出たら案内に従ってください。開けないときは、手元のPCで試せます。

このページのコマンドは、bashやzsh用です。Windowsでは、Cloud Shell、WSL、Git Bashのどれかを使ってください。

```bash
terraform version
```

`Terraform v1.x.x` と出れば、準備は終わりです。

## ステップ1：ファイルを用意する { #files }

専用のフォルダを作ります。

```bash
mkdir -p ~/tf-local && cd ~/tf-local
```

次の内容を `main.tf` という名前で保存します。Cloud Shellなら、`nano main.tf` で開いて貼り付け、Ctrl+O → Enter → Ctrl+X で保存できます。

```hcl
# ---- Terraform本体とプロバイダのバージョン ----
terraform {
  required_version = ">= 1.0"

  required_providers {
    local = {
      source  = "hashicorp/local"
      version = "~> 2.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.0"
    }
  }
}

# ---- 入力：あいさつの言葉は変数で受け取る ----
variable "greeting" {
  description = "ファイルに書くあいさつ"
  type        = string
  default     = "Hello"
}

# ---- リソース1：ランダムな名前 ----
resource "random_pet" "name" {
  length = 2 # 単語の数
}

# ---- リソース2：手元に置くファイル ----
resource "local_file" "hello" {
  filename = "${path.module}/hello.txt"
  content  = "${var.greeting}, ${random_pet.name.id}!\n"
}

# ---- 出力：作ったあとに知りたい値 ----
output "pet_name" {
  description = "決まった名前"
  value       = random_pet.name.id
}
```

同じファイルは、このサイトのリポジトリの[examples/local-files](https://github.com/atinfinity/terraform-intro/tree/main/examples/local-files)にもあります。

`resource` ブロック1つが、作るもの1つです。ファイルの `content` では、`random_pet.name.id` と書いて、もう1つのリソースの値を**参照**しています。この参照から、Terraformは「先に名前、次にファイル」という順番を判断します。

!!! warning "同じ名前のファイルがあると、上書きされる"

    `local_file` は、同じ場所に `hello.txt` がすでにあっても、確認なしで上書きします。必ず、新しく作った空のフォルダで試してください。

## ステップ2：init で準備する { #init }

```bash
terraform init
```

`Terraform has been successfully initialized!` と出れば成功です。`local` と `random` の2つの**プロバイダ**（Terraformのプラグイン）がダウンロードされました。

## ステップ3：plan で差分を見る { #plan }

```bash
terraform plan
```

作られるものが `+` 付きで並び、最後にまとめが出ます。まだ何も作られていません。

```text
Plan: 2 to add, 0 to change, 0 to destroy.
```

`content` などに出る `(known after apply)` は、作ってみるまで決まらない値です。ランダムな名前がまだ決まっていないので、ファイルの中身も決まっていません。

## ステップ4：apply で作る { #apply }

```bash
terraform apply
```

同じ差分がもう一度表示され、`Enter a value:` と聞かれます。`yes` と入力します。名前は毎回ランダムなので、下の例とは違うものになります。

```text
Apply complete! Resources: 2 added, 0 changed, 0 destroyed.

Outputs:

pet_name = "native-pup"
```

できたファイルを確かめます。

```bash
cat hello.txt
```

`Hello, native-pup!` のように出れば成功です。もう一度 `terraform plan` を実行すると、`No changes.` と表示されます。コードと実物が同じなら、Terraformは何もしません。

## ステップ5：コードを変えて、作り直しを見る { #replace }

`main.tf` の `greeting` の `default` を、`"Hello"` から `"Hi"` に書き換えます。

```hcl
  default     = "Hi"
```

```bash
terraform plan
```

ファイルに `-/+` が付き、`content` の行に `# forces replacement` と出ます（下は一部です）。

```text
  # local_file.hello must be replaced
-/+ resource "local_file" "hello" {
      ~ content              = <<-EOT # forces replacement
          - Hello, native-pup!
          + Hi, native-pup!
        EOT
...
Plan: 1 to add, 0 to change, 1 to destroy.
```

`-/+` は、**一度消して作り直す**という意味です。`local_file` は、中身が変わると作り直されます。`random_pet` は変えていないので、名前は同じままです。

クラウドでは、作り直しでデータが消えることがあります。`yes` と答える前に、`-` や `-/+` がないかを見る習慣を、ここで付けておきましょう。今回は困るものがないので、反映します。

```bash
terraform apply
cat hello.txt
```

`Hi, native-pup!` のように、あいさつだけが変わります。

## ステップ6：状態ファイルを見る { #state }

フォルダの中を見ると、`terraform.tfstate` というファイルが増えています。Terraformが自分の作ったものを覚えておくための記録で、**状態ファイル**と呼びます。中身は、ファイルを直接開かずにコマンドで見ます。

```bash
terraform state list
```

```text
local_file.hello
random_pet.name
```

## ステップ7：手で変えて、ずれを見る { #drift }

Terraformで作ったファイルを、手で書き換えるとどうなるでしょうか。

```bash
echo "手で足した行" >> hello.txt
terraform plan
```

```text
Plan: 1 to add, 0 to change, 0 to destroy.
```

`local_file` は、中身が記録と違うと「作ったファイルがなくなった」とみなし、もう一度作ろうとします。ファイルを消した場合も同じです。このように、コードと実物がずれた状態を**ドリフト**と呼びます。

```bash
terraform apply
cat hello.txt
```

手で足した行がなくなり、コードのとおりの中身に戻ります。Terraformで管理すると決めたものは、コードのほうを直しましょう。

!!! note "ずれの見え方は、リソースによって違う"

    クラウドのリソースでは、ずれた設定だけを直す `~`（変更）になることもよくあります。[最初のバケットを作る](tutorial-first-bucket.md#drift)では、その例を試します。

## ステップ8：destroy で片付ける { #cleanup }

```bash
terraform destroy
```

消えるものが `-` 付きで表示されます。今回作った2つだけであることを確かめて、`yes` と入力します。1つしか出ないときは、`hello.txt` が手で書き換えられたままです。`no` と答え、ステップ7の `terraform apply` で戻してからやり直してください。

```text
Destroy complete! Resources: 2 destroyed.
```

`ls` を実行すると、`hello.txt` がなくなっています。`main.tf` は残るので、`terraform apply` でまた作れます。そのときは、名前も新しく決まります。

## クラウドでは何が変わるか { #next }

| | このページ | Google Cloud |
| --- | --- | --- |
| 流れ | `init` → `plan` → `apply` → `destroy` | **同じ** |
| プロバイダ | `local`、`random` | `google` |
| 認証とプロジェクト | いらない | 必要 |
| 料金 | かからない | 作るものによってかかる |

## よくあるつまずき { #troubleshooting }

| 症状 | よくある原因 | 対処 |
| --- | --- | --- |
| `terraform: command not found` | Terraformが入っていない。Cloud Shellでは、開き直して `PATH` の設定が消えた | [インストール](setup.md#install)を確かめる |
| `No configuration files`、または `init` で `Terraform initialized in an empty directory!` | `main.tf` のあるフォルダにいない | `cd ~/tf-local` で移動する |
| `Inconsistent dependency lock file` | `init` をまだ実行していない | `terraform init` を実行する |
| `Apply cancelled.` と出て、何も作られない | `yes` 以外を入力した | もう一度 `terraform apply` を実行し、`yes` と入力する |

次は、[インストールと準備](setup.md)の残りを済ませて、[最初のバケットを作る](tutorial-first-bucket.md)に進みましょう。課金を設定しない場合は、[HCLの基本](hcl.md)を読んだあと、[式と関数](expressions.md)、[同じものを複数作る](for-each.md)、[エラーメッセージの読み方](errors.md)、[importブロックを課金なしで試す](import-local.md)、[terraform test](testing.md)、[静的チェック](static-check.md)も手を動かして試せます。
