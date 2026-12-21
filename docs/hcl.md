# HCLの基本

Terraformのコードは、**HCL**（HashiCorp Configuration Language）という書式で書きます。[最初のバケットを作る](tutorial-first-bucket.md)チュートリアルのコードを読み解き、変数やくり返しを足していきます。

このページは、読むだけでかまいません。コードの全体は[examples/hcl-basics](https://github.com/atinfinity/terraform-intro/tree/main/examples/hcl-basics)にあります。

## ブロックと引数 { #block }

HCLは、**ブロック**と、その中に並べる**引数**（`名前 = 値`）でできています。

<figure markdown="span">
  ![resourceブロックの構造。resourceがブロックの種類、google_storage_bucketがリソースの種類、firstがコードの中での名前で、波かっこの中に引数が並ぶ](images/hcl-block.png){ .diagram }
  <figcaption>2つの名前に注意：firstはコードの中だけの名前、nameはGoogle Cloud上の名前</figcaption>
</figure>

どんな引数があるかは、リソースの種類ごとに決まっています。[プロバイダの公式ドキュメント](https://registry.terraform.io/providers/hashicorp/google/latest/docs)で、リソース名を検索して調べます。`Required` は必須、`Optional` は省略できる引数です。

コメントは `#` で始めます。ブロックを書く順番は、結果に影響しません。

## 値の種類 { #types }

| 型 | 例 |
| --- | --- |
| 文字列 `string` | `"us-central1"` |
| 数値 `number` | `10` |
| 真偽値 `bool` | `true` |
| リスト `list(string)` | `["a", "b"]`（順番がある） |
| セット `set(string)` | 重複がなく、順番もない集まり |
| マップ `map(string)` | `{ env = "dev" }` |

文字列の中に値を埋め込むには、`"${var.project_id}-app"` のように `${ }` で囲みます。値だけを使うなら、`var.project_id` とそのまま書きます。

## 参照 { #reference }

| 書き方 | 指すもの |
| --- | --- |
| `var.project_id` | 変数 |
| `local.prefix` | ローカル値 |
| `google_storage_bucket.first.name` | リソースの値 |
| `path.module` | その `.tf` ファイルがあるフォルダ |

リソースがほかのリソースを参照していると、Terraformは参照される側を先に作ります。消すときは逆の順番です。そのため、順番を自分で書く場面はほとんどありません。

## 変数：外から値を受け取る { #variable }

環境によって変わる値は、`variable` にします。`default` を書くと省略でき、`validation` を書くと、間違った値を早めに止められます。

```hcl
variable "env" {
  description = "環境の名前"
  type        = string
  default     = "dev"

  validation {
    condition     = contains(["dev", "prod"], var.env)
    error_message = "env には dev か prod を指定してください。"
  }
}
```

値の渡し方はいくつかあります。同じ変数に複数の方法で値を渡すと、**下にあるものほど優先**されます。

| 渡し方 | 例 | 向いている場面 |
| --- | --- | --- |
| `default` | `default = "dev"` | いつもの値があるとき |
| 環境変数 | `export TF_VAR_env=dev` | 手元で一時的に渡すとき |
| `terraform.tfvars` | `env = "dev"` | ファイルに書いておきたいとき（自動で読み込まれる） |
| `*.auto.tfvars` | `env = "dev"` | 値を複数のファイルに分けたいとき（自動で読み込まれる） |
| コマンドの指定 | `-var="env=prod"`、`-var-file=prod.tfvars` | そのときだけ変えたいとき |

!!! warning "sensitive = true でも、状態ファイルには残る"

    変数に `sensitive = true` を付けると、`plan` や `apply` の画面では値が隠れます。ただし、[状態ファイル](state.md)には**そのままの値**が書かれます。パスワードなどを書いた `tfvars` も、Gitに入れないでください。

## ローカル値：くり返す値に名前を付ける { #locals }

同じ式を何度も書くときは、`locals` に名前を付けてまとめます。変数と違い、外からは変えられません。

```hcl
locals {
  prefix = "${var.project_id}-${var.env}"

  labels = {
    env        = var.env
    managed_by = "terraform"
  }
}
```

定義するときは `locals`、使うときは `local.prefix` です。使うときは `s` が付きません。

## くり返し：for_each { #for-each }

似たリソースを複数作るときは、`for_each` を使います。渡した集まりの要素ごとに、リソースが1つずつできます。

```hcl
variable "bucket_names" {
  description = "作るバケットの用途"
  type        = set(string)
  default     = ["images", "logs"]
}

resource "google_storage_bucket" "app" {
  for_each = var.bucket_names

  name     = "${local.prefix}-${each.key}"
  location = var.region
  labels   = local.labels

  uniform_bucket_level_access = true
  public_access_prevention    = "enforced"

  versioning {
    enabled = var.env == "prod"
  }
}
```

`each.key` に、要素の値が入ります。この例では `images` 用と `logs` 用の2つのバケットができ、コードの中では `google_storage_bucket.app["images"]` のように区別します。

`var.env == "prod"` は、本番のときだけ `true` になる式です。条件で値を選ぶなら、`var.env == "prod" ? 10 : 1` のようにも書けます。

!!! tip "countとの使い分け"

    `count = 2` のように、個数でくり返す方法もあります。ただし番号で区別するため、途中の要素を消すと後ろの番号がずれ、関係のないリソースまで作り直しになることがあります。名前で区別できるものは `for_each` にしましょう。[同じものを複数作る](for-each.md)で、違いを実際に試せます。

## 出力：結果を取り出す { #output }

```hcl
output "bucket_urls" {
  description = "用途ごとのバケットのURL"
  value       = { for key, bucket in google_storage_bucket.app : key => bucket.url }
}
```

`{ for ... }` は、くり返して作ったリソースから、必要な値だけを集める書き方です（[for式](expressions.md#for)）。`apply` のあとに表示され、`terraform output` でいつでも見直せます。

## ファイルの分け方 { #files }

同じフォルダの `.tf` ファイルは、まとめて1つのコードとして扱われます。ファイル名は自由ですが、次の分け方がよく使われます。

| ファイル | 書くもの |
| --- | --- |
| `versions.tf` | `terraform` ブロックと `provider` ブロック |
| `variables.tf` | `variable` ブロック |
| `main.tf` | `resource` ブロックと `locals` |
| `outputs.tf` | `output` ブロック |

小さいうちは `main.tf` 1つで十分です。サブフォルダの `.tf` は自動では読み込まれません。

次は、[式と関数をterraform consoleで試して](expressions.md)みましょう。急ぐ場合は、[状態ファイル](state.md)に進んでもかまいません。
