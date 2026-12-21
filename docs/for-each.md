# 同じものを複数作る：countとfor_each

似たリソースをいくつも作るとき、同じ `resource` ブロックを並べる必要はありません。くり返しの書き方には、`count` と `for_each` の2つがあります。

このページでは、**途中の1つを消したときに何が起きるか**を、両方で比べます。サーバーの代わりに、ランダムな名前を作るだけなので、**課金の設定も認証もいりません。** 所要時間は20分程度です。

| | `count` | `for_each` |
| --- | --- | --- |
| 渡すもの | 個数（数値） | 名前の集まり（セットかマップ） |
| 区別のしかた | **番号**：`server[0]`、`server[1]` | **名前**：`server["web"]`、`server["db"]` |
| 途中の1つを消すと | 後ろの番号がずれ、**関係のないものまで変わる** | 消したものだけが消える |
| 向いている場面 | 作るか作らないかの切り替え、まったく同じものを並べる | 名前や役割で区別できるもの（**多くの場合はこちら**） |

[課金なしで試す](tutorial-local.md)と[HCLの基本](hcl.md)を先に読んでおいてください。コマンドはbashやzsh用です。Windowsでは、Cloud Shell、WSL、Git Bashのどれかを使ってください。

## ステップ1：countで3つ作る { #count }

専用のフォルダを作ります。

```bash
mkdir -p ~/tf-repeat && cd ~/tf-repeat
```

次の内容を `main.tf` という名前で保存します。

```hcl
terraform {
  required_version = ">= 1.1" # moved ブロックに必要

  required_providers {
    random = {
      source  = "hashicorp/random"
      version = "~> 3.0"
    }
  }
}

variable "servers" {
  description = "サーバーの役割"
  type        = list(string)
  default     = ["web", "batch", "db"]
}

# サーバーの代わりに、「役割-ランダムな単語」という名前を作る
resource "random_pet" "server" {
  count = length(var.servers)

  prefix = var.servers[count.index]
  length = 1
}

output "server_names" {
  description = "できた名前"
  value       = random_pet.server[*].id
}
```

| 書いてあること | 意味 |
| --- | --- |
| `count = length(var.servers)` | リストの要素の数だけ作る。今は3つ |
| `count.index` | 何番目か。**0から**始まる |
| `var.servers[count.index]` | リストの中の、その番号の要素 |
| `random_pet.server[*].id` | 全部の `id` を、リストで取り出す |

```bash
terraform init
terraform apply
```

`Plan: 3 to add` を確かめて、`yes` と入力します。単語はランダムなので、下の例とは違うものになります。

```text
server_names = [
  "web-skink",
  "batch-elf",
  "db-bluegill",
]
```

状態ファイルには、番号で記録されています。

```bash
terraform state list
```

```text
random_pet.server[0]
random_pet.server[1]
random_pet.server[2]
```

## ステップ2：途中の1つを消してみる { #shift }

`batch` がいらなくなったとします。`main.tf` の `default` から消します。

```hcl
  default     = ["web", "db"]
```

```bash
terraform plan
```

消したいのは1つだけなのに、**2つ消えて、1つ作られる**計画になります（下は一部です）。

```text
  # random_pet.server[1] must be replaced
-/+ resource "random_pet" "server" {
      ~ id        = "batch-elf" -> (known after apply)
      ~ prefix    = "batch" -> "db" # forces replacement
    }

  # random_pet.server[2] will be destroyed
  # (because index [2] is out of range for count)
  - resource "random_pet" "server" {
      - id        = "db-bluegill" -> null
...
Plan: 1 to add, 0 to change, 2 to destroy.
```

`db` は2番から1番にずれました。Terraformは番号で区別するので、「1番を `batch` から `db` に作り直し、2番を消す」と考えます。

| 番号 | 変える前 | 変えたあと | 起きること |
| --- | --- | --- | --- |
| 0 | `web` | `web` | 変わらない |
| 1 | `batch` | `db` | 作り直し |
| 2 | `db` | なし | 削除 |

`db` は変えたつもりがないのに、元の `db-bluegill` は消え、別の名前の新しいものになります。

!!! danger "本物のデータベースなら、データが消える"

    このページで変わるのは名前だけです。データベースやディスクで同じことが起きると、中のデータも消えます。`plan` で、触っていないはずのものに `-` や `-/+` が付いていたら、`apply` せずに原因を調べてください。

`apply` はせずに、`default` を元に戻します。

```hcl
  default     = ["web", "batch", "db"]
```

`terraform plan` で `No changes.` と出れば、元どおりです。

## ステップ3：for_eachに書き換える { #for-each }

`main.tf` の中身を、次の内容に置き換えます。

```hcl
terraform {
  required_version = ">= 1.1" # moved ブロックに必要

  required_providers {
    random = {
      source  = "hashicorp/random"
      version = "~> 3.0"
    }
  }
}

variable "servers" {
  description = "サーバーの役割"
  type        = set(string)
  default     = ["web", "batch", "db"]
}

# サーバーの代わりに、「役割-ランダムな単語」という名前を作る
resource "random_pet" "server" {
  for_each = var.servers

  prefix = each.key
  length = 1
}

output "server_names" {
  description = "できた名前"
  value       = { for role, pet in random_pet.server : role => pet.id }
}
```

変えたのは、次の4か所です。

| 変える前 | 変えたあと | 理由 |
| --- | --- | --- |
| `list(string)` | `set(string)` | `for_each` には、セットかマップを渡す |
| `count = length(var.servers)` | `for_each = var.servers` | 個数ではなく、名前の集まりを渡す |
| `var.servers[count.index]` | `each.key` | 今作っているものの名前 |
| `random_pet.server[*].id` | `{ for role, pet in ... }` | 名前と結果の組で取り出す（[for式](expressions.md#for)） |

ここで、いったん `plan` を見ます。

```bash
terraform plan
```

```text
Plan: 3 to add, 0 to change, 3 to destroy.
```

全部作り直しになってしまいます。`server[0]` と `server["web"]` が同じものだとは、Terraformにはわからないからです。まだ `apply` はしません。

## ステップ4：作り直さずに移す { #moved }

どの番号がどの名前になったかを、`moved` ブロックで教えます。次の内容を `moved.tf` という名前で保存します。

```hcl
moved {
  from = random_pet.server[0]
  to   = random_pet.server["web"]
}

moved {
  from = random_pet.server[1]
  to   = random_pet.server["batch"]
}

moved {
  from = random_pet.server[2]
  to   = random_pet.server["db"]
}
```

```bash
terraform apply
```

3つとも `has moved to` になり、作るものも消すものも**0**です。確かめてから `yes` と入力します。

```text
  # random_pet.server[1] has moved to random_pet.server["batch"]
...
Plan: 0 to add, 0 to change, 0 to destroy.
```

```text
server_names = {
  "batch" = "batch-elf"
  "db" = "db-bluegill"
  "web" = "web-skink"
}
```

ランダムな単語が、ステップ1と同じままなら成功です。`moved` について詳しくは、[名前の変更](refactoring.md)のページで説明しています。

## ステップ5：もう一度、途中の1つを消す { #remove }

ステップ2と同じように、`batch` を消します。

```hcl
  default     = ["web", "db"]
```

```bash
terraform apply
```

今度は、`batch` だけが消えます。`Plan: 0 to add, 0 to change, 1 to destroy.` を確かめて、`yes` と入力します。

```text
  # random_pet.server["batch"] will be destroyed
  # (because key ["batch"] is not in for_each map)
...
server_names = {
  "db" = "db-bluegill"
  "web" = "web-skink"
}
```

`db` は、元の名前のままです。逆に `default` に `"api"` を足せば、`api` だけが作られます。

!!! note "シェルで名前を指定するとき"

    `["db"]` の `"` はシェルにも意味がある記号なので、全体を `'` で囲みます。

    ```bash
    terraform state show 'random_pet.server["db"]'
    ```

## 1つずつ設定を変えたいとき { #map }

この節と次の節は、読むだけでかまいません。先に試したい場合は、別のフォルダを作り、下のコードだけを `main.tf` に書いてください。そのフォルダで `terraform init` から始め、終わったら `terraform destroy` で片付けます。

名前ごとに違う値を持たせるなら、セットの代わりに**マップ**を渡します。`each.key` に名前、`each.value` に値が入ります。

```hcl
variable "servers" {
  type = map(number)
  default = {
    web = 1
    db  = 3
  }
}

resource "random_pet" "server" {
  for_each = var.servers

  prefix = each.key
  length = each.value
}
```

この例では、`web` は1単語、`db` は3単語の名前になります。

## countが向いている場面 { #when-count }

`count` は、**作るか作らないかの切り替え**によく使います。

```hcl
variable "create_batch" {
  type    = bool
  default = false
}

resource "random_pet" "batch" {
  count = var.create_batch ? 1 : 0

  prefix = "batch"
}

output "batch" {
  value = one(random_pet.batch[*].id)
}
```

`true` なら1つ、`false` なら0個です。`one()` は、要素が1つならその値を、0個なら `null`（値なし）を返します。

## 片付ける { #cleanup }

```bash
terraform destroy
```

`Plan: 0 to add, 0 to change, 2 to destroy.` を確かめて、`yes` と入力します。

同じファイルは、このサイトのリポジトリの[examples/repeat](https://github.com/atinfinity/terraform-intro/tree/main/examples/repeat)にもあります。

## よくあるつまずき { #troubleshooting }

| 症状 | よくある原因 | 対処 |
| --- | --- | --- |
| `Invalid for_each argument`（`list of string` と出る） | リストをそのまま渡した | 変数の型を `set(string)` にするか、`toset(...)` で囲む |
| `Invalid for_each argument`（`known only after apply` と出る） | 作るまで決まらない値を、名前に使った | 名前には、コードに書いた値を使う。決まらない値は、マップの値の側に入れる |
| `Missing resource instance key` | `random_pet.server.id` のように、どれかを指定していない | `random_pet.server["web"].id` のように名前を付ける |
| `Invalid index` | ない名前や番号を指定した | `terraform state list` で、今ある名前を確かめる |
| `Invalid combination of "count" and "for_each"` | 1つのブロックに両方を書いた | どちらか1つにする |

次は、[エラーメッセージの読み方](errors.md)を練習しましょう。
