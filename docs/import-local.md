# importブロックを課金なしで試す

`import` ブロックを使うと、Terraformの外で作られたものを、あとから管理に入れられます。ふつうはバケットやVMに使いますが、このページでは `random` プロバイダの値を「すでにある実物」に見立てて練習します。クラウドに何も作らないので、課金の設定がなくても試せます。

[課金なしで試す](tutorial-local.md)と[状態ファイル](state.md)を先に読んでおいてください。所要時間は15〜20分程度です。本物のバケットを取り込む手順は、[既存リソースの取り込みと名前変更](refactoring.md)で説明しています。

!!! note "このページの見立て"

    次の2つの値が、Terraformを使う前から決まっていて、すでに使われているとします。

    | 値 | 例えば | Terraformで表すリソース |
    | --- | --- | --- |
    | `k3x9q2` | チームで決めた、名前の末尾につける文字 | `random_string` |
    | `8081`（8000〜8999の中から選んだもの） | アプリが使っているポート番号 | `random_integer` |

    コードに `resource` を書いて `apply` すると、新しい値が作られてしまいます。今の値をそのまま使い続けたいので、取り込みます。

## 1. 準備する { #setup }

Terraformが使える環境（Cloud Shellか、[Terraformを入れた](setup.md)PC）で、新しいフォルダを作ります。

```bash
mkdir -p ~/tf-import-local && cd ~/tf-import-local
```

次の内容を `main.tf` に保存します。この時点では、`resource` ブロックはありません。

```hcl
terraform {
  required_version = ">= 1.5" # import ブロックに必要

  required_providers {
    random = {
      source  = "hashicorp/random"
      version = "~> 3.0"
    }
  }
}
```

```bash
terraform init
```

## 2. importブロックを書く { #import-block }

次の内容を `import.tf` に保存します。`to` は取り込み先のコードでの名前、`id` は取り込む実物を指す文字列です。

```hcl
# 取り込む実物と、取り込み先の名前
import {
  to = random_string.suffix
  id = "k3x9q2" # 値そのもの
}

import {
  to = random_integer.port
  id = "8081,8000,8999" # 値,最小,最大
}
```

`id` の書き方は、リソースの種類ごとに違います。Terraform Registryの各リソースのページで、いちばん下の「Import」の節に書かれています。

| リソース | `id` の書き方 | 例 |
| --- | --- | --- |
| `random_string` | 値そのもの | `k3x9q2` |
| `random_integer` | `値,最小,最大` | `8081,8000,8999` |
| `google_storage_bucket` | `プロジェクトID/バケット名` など | [既存リソースの取り込み](refactoring.md#import)を参照 |

## 3. コードの下書きを作らせる { #generate }

まだ `resource` ブロックを書いていません。`-generate-config-out` を付けて `plan` を実行すると、実物の値から下書きを作ってくれます。

```bash
terraform plan -generate-config-out=generated.tf
```

```text
  # random_integer.port will be imported
  # (config will be generated)
    resource "random_integer" "port" {
        id     = "8081"
        max    = 8999
        min    = 8000
        result = 8081
    }

  # random_string.suffix will be imported
  # (config will be generated)
    resource "random_string" "suffix" {
        id          = "k3x9q2"
        length      = 6
（略）
    }

Plan: 2 to import, 0 to add, 0 to change, 0 to destroy.

Warning: Config generation is experimental
```

`2 to import` は「2つを取り込む」、`0 to add` は「新しく作るものはない」という意味です。`Warning` は、下書きを作る機能が試験的な扱いだという知らせです。エラーではありません。

できた `generated.tf` を開きます。

```hcl
# __generated__ by Terraform
# Please review these resources and move them into your main configuration files.

# __generated__ by Terraform from "8081,8000,8999"
resource "random_integer" "port" {
  keepers = null
  max     = 8999
  min     = 8000
  seed    = null
}

# __generated__ by Terraform from "k3x9q2"
resource "random_string" "suffix" {
  keepers          = null
  length           = 6
  lower            = true
  min_lower        = 0
  min_numeric      = 0
  min_special      = 0
  min_upper        = 0
  numeric          = true
  override_special = null
  special          = true
  upper            = true
}
```

文字数の `length = 6` や、範囲の `min`、`max` が、実物から読み取られています。この時点では、まだ状態ファイルに何も記録されていません。

## 4. 取り込む { #apply }

```bash
terraform apply
```

取り込みの内容が表示されるので、`yes` と入力します。

```text
Apply complete! Resources: 2 imported, 0 added, 0 changed, 0 destroyed.
```

状態ファイルに記録されたことを確かめます。

```bash
terraform state list
```

```text
random_integer.port
random_string.suffix
```

`terraform state show random_string.suffix` を実行すると、`result = "k3x9q2"` と、元の値のまま記録されていることがわかります。

## 5. 下書きを整える { #tidy }

`generated.tf` は、そのままでも動きます。ただし、`= null` の行や、初期値と同じ値まで書かれていて、読みにくくなっています。必要な行だけを `main.tf` に移します。

先に、下書きと `import.tf` を消します。下書きを残したまま同じブロックを `main.tf` に書くと、名前が重なってエラーになるためです。

```bash
rm generated.tf import.tf
```

続けて、`main.tf` の最後に、次の2つのブロックを足します。

```hcl
# 前から使っている名前の末尾（取り込んだもの）
resource "random_string" "suffix" {
  length = 6
}

# 前から使っているポート番号（取り込んだもの）
resource "random_integer" "port" {
  min = 8000
  max = 8999
}
```

`lower = true` などは、書かなくても同じ値になるので省きました。保存したら、`plan` を実行します。

```bash
terraform plan
```

```text
No changes. Your infrastructure matches the configuration.
```

`No changes.` と出れば、整えたコードと実物が一致しています。取り込みが終わったあとの `import` ブロックは、残しておいても取り込みはくり返されません。このページでは、読みやすくするために消しました。

??? tip "下書きを使わずに、resourceを自分で書いてもよい"

    `import.tf` と、整えたあとの `main.tf` を最初から並べて `plan` しても、`Plan: 2 to import` になります。書く内容がわかっているときは、下書きを作らなくてもかまいません。この形のファイルは、[examples/import-local](https://github.com/atinfinity/terraform-intro/tree/main/examples/import-local)にあります。

## 6. 実物と違う値を書くとどうなるか { #replace }

取り込んだあとのコードの値は、実物と合わせておく必要があります。わざと `main.tf` の `length = 6` を `length = 8` に変えて、`plan` を実行してみます。

```text
  # random_string.suffix must be replaced
-/+ resource "random_string" "suffix" {
      ~ id          = "k3x9q2" -> (known after apply)
      ~ length      = 6 -> 8 # forces replacement
      ~ result      = "k3x9q2" -> (known after apply)
        # (9 unchanged attributes hidden)
    }

Plan: 1 to add, 0 to change, 1 to destroy.
```

`must be replaced` は「消して作り直す」という意味です。このまま `apply` すると、せっかく取り込んだ `k3x9q2` が消えて、別の値になります。`# forces replacement` の付いた行が原因です。

!!! warning "取り込んだあとの plan は、必ず読む"

    本物のバケットやデータベースで同じことが起きると、中のデータごと消えてしまいます。`import` のあとは、`plan` が `No changes.` になるまでコードを直してから、ほかの変更に進みましょう。

確かめたら、`length = 6` に戻しておきます。

## 7. まとめて取り込む（for_each） { #for-each }

Terraform 1.7以降では、`import` ブロックに `for_each` を書けます。同じ種類のものを、まとめて取り込めます。別のフォルダ（例えば `~/tf-import-each`）に、次の内容の `main.tf` を作ります。

```hcl
terraform {
  required_version = ">= 1.7" # import ブロックの for_each に必要

  required_providers {
    random = {
      source  = "hashicorp/random"
      version = "~> 3.0"
    }
  }
}

locals {
  # 取り込むポート番号の一覧
  ports = {
    web = { result = 8081, min = 8000, max = 8999 }
    api = { result = 9090, min = 9000, max = 9999 }
  }
}

import {
  for_each = local.ports
  to       = random_integer.port[each.key]
  id       = "${each.value.result},${each.value.min},${each.value.max}"
}

resource "random_integer" "port" {
  for_each = local.ports
  min      = each.value.min
  max      = each.value.max
}
```

`terraform init` のあと、`terraform plan` を実行します。

```text
  # random_integer.port["api"] will be imported
（略）
  # random_integer.port["web"] will be imported
（略）
Plan: 2 to import, 0 to add, 0 to change, 0 to destroy.
```

`terraform apply` で取り込むと、`terraform state list` に `random_integer.port["api"]` と `random_integer.port["web"]` が並びます。

!!! note "for_each のときは、下書きを作れない"

    `resource` ブロックを書かずに `-generate-config-out` を付けると、`Error: Invalid import 'to' expression` と `The target resource does not use for_each.` が出ます。`for_each` で取り込むときは、`resource` ブロックを自分で書きます。

同じファイルは、[examples/import-local/for-each](https://github.com/atinfinity/terraform-intro/tree/main/examples/import-local/for-each)にあります。`for_each` の書き方は、[同じものを複数作る](for-each.md)で説明しています。

## terraform importコマンドとの違い { #cli }

ブロックの代わりに、`terraform import random_string.suffix k3x9q2` のようなコマンドでも取り込めます。古い記事ではこちらがよく使われています。

| | `import` ブロック | `terraform import` コマンド |
| --- | --- | --- |
| 使えるバージョン | 1.5以降 | 古くから |
| 取り込む前の確認 | `plan` で確かめられる | すぐに状態ファイルに書き込まれる |
| コードのレビュー | ファイルに残るので、プルリクエストで見てもらえる | コマンドなので残らない |
| 複数をまとめて | `for_each` でできる | 1つずつ実行する |
| 下書きの生成 | `-generate-config-out` でできる | できない。`resource` ブロックを先に書いておく |

これから書くなら、`import` ブロックをおすすめします。

## 片付ける { #cleanup }

ステップ1のフォルダと、ステップ7のフォルダで、それぞれ実行します。

```bash
terraform destroy
```

`random` のリソースは、クラウドにもPCにも実物がないので、消えるのは状態ファイルの記録だけです。`Destroy complete! Resources: 2 destroyed.` と出たら、フォルダの中身を確かめてから消してください。

## よくあるつまずき { #troubleshooting }

| 症状 | よくある原因 | 対処 |
| --- | --- | --- |
| `Target generated file already exists` | `-generate-config-out` に、すでにあるファイル名を指定した | 中身を確かめてから消すか、別の名前を指定する |
| `Configuration for import target does not exist` | `to` に書いたリソースがコードになく、`-generate-config-out` も付けていない | `-generate-config-out` を付けるか、`resource` ブロックを書く |
| `Import Random Integer Error`（`expecting {result},{min},{max}` と出る） | `id` の書き方が、リソースの種類に合っていない | Registryの「Import」の節で、書き方を確かめる |
| `Invalid import 'to' expression`（`does not use for_each` と出る） | `for_each` の取り込みで、`resource` ブロックがない、または `resource` ブロックに `for_each` が付いていない | `for_each` 付きの `resource` ブロックを自分で書く |
| `Duplicate resource "random_string" configuration` | `generated.tf` を残したまま、同じブロックを `main.tf` に書いた | `generated.tf` の中身を確かめてから消す |
| `Unsupported Terraform Core version` | Terraformが古い。ステップ7には1.7以降が必要 | [インストールと準備](setup.md#install)の手順で、新しいものを入れる |
| 取り込んだあとの `plan` で `must be replaced` と出る | コードの値が、実物と違う | `# forces replacement` の行を、実物の値に合わせる |
| `Warning: Config generation is experimental` | 下書きの生成が、試験的な機能だという知らせ | そのまま進めてよい。下書きは必ず読んでから使う |

次は、本物のバケットで[既存リソースの取り込みと名前変更](refactoring.md)を試してみましょう。こちらは課金の設定が必要です。
