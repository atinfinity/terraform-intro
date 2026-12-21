# 式と関数をterraform consoleで試す

`terraform console` は、Terraformの式を1行ずつ打って、結果をその場で確かめられるコマンドです。`apply` しなくても、書いた式が思ったとおりの値になるかがわかります。

クラウドには接続しないので、**課金の設定も認証もいりません。** 所要時間は15〜20分程度です。[HCLの基本](hcl.md)を先に読み、Terraformを[インストール](setup.md#install)しておいてください。コマンドはbashやzsh用です。Windowsでは、Cloud Shell、WSL、Git Bashのどれかを使ってください。

## 準備する { #prepare }

```bash
mkdir -p ~/tf-console && cd ~/tf-console
```

次の内容を `main.tf` という名前で保存します。リソースはなく、値だけを書いたコードです。

```hcl
variable "env" {
  description = "環境の名前"
  type        = string
  default     = "dev"
}

variable "servers" {
  description = "サーバーの役割と台数"
  type        = map(number)
  default = {
    web   = 2
    batch = 1
    db    = 1
  }
}

locals {
  zones  = ["us-central1-a", "us-central1-b", "us-central1-c"]
  prefix = "my-app-${var.env}"
}
```

```bash
terraform console
```

`>` が出たら、式を打って Enter を押します。

```text
> 1 + 2
3
> var.env
"dev"
> local.prefix
"my-app-dev"
```

終わるときは `exit` と打つか、Ctrl+D を押します。

このコードはプロバイダを使わないので、`terraform init` はいりません。プロバイダを使うコードのフォルダでは、先に `init` をしてください。同じファイルは[examples/expressions](https://github.com/atinfinity/terraform-intro/tree/main/examples/expressions)にもあります。

!!! tip "main.tfを書き換えたら、開き直す"

    `console` は、始めたときのコードを使い続けます。ファイルを変えたら、`exit` で終わってから、もう一度 `terraform console` を実行します。

## 値を取り出す { #access }

ここからは、`>` のあとを順に打ってみてください。

```text
> "${local.prefix}-logs"
"my-app-dev-logs"
> local.zones[0]
"us-central1-a"
> var.servers["web"]
2
> length(local.zones)
3
```

リストは番号で、マップは名前で取り出します。番号は**0から**始まるので、3つあるリストの最後は `[2]` です。`local.zones[3]` は `Invalid index` というエラーになります。

## 条件で選ぶ { #condition }

`条件 ? 正しいときの値 : 違うときの値` と書きます。

```text
> var.env == "prod"
false
> var.env == "prod" ? 3 : 1
1
```

本番ではどうなるかも、変数を渡して確かめられます。いったん `exit` で終わり、次のように開き直します。

```bash
terraform console -var env=prod
```

```text
> local.prefix
"my-app-prod"
```

確かめたら `exit` で終わり、`terraform console` で開き直してください。

## for式：集まりを作り替える { #for }

`for` 式は、リストやマップの要素を1つずつ取り出して、新しい集まりを作ります。

| 書き方 | できるもの |
| --- | --- |
| `[for 要素 in リスト : 値]` | リスト |
| `[for キー, 値 in マップ : 値]` | リスト |
| `{ for キー, 値 in マップ : キー => 値 }` | マップ |
| 最後に `if 条件` を付ける | 条件に合う要素だけ |

```text
> [for z in local.zones : upper(z)]
[
  "US-CENTRAL1-A",
  "US-CENTRAL1-B",
  "US-CENTRAL1-C",
]
> [for role, n in var.servers : "${role}-${n}"]
[
  "batch-1",
  "db-1",
  "web-2",
]
> { for role, n in var.servers : role => n * 2 }
{
  "batch" = 2
  "db" = 2
  "web" = 4
}
> [for role, n in var.servers : role if n > 1]
[
  "web",
]
```

マップは、書いた順番ではなく**キーの文字順**に並びます。`main.tf` では `web` が先頭でも、結果では `batch` が先頭です。

`for` 式は**値**を作るものです。リソースを複数作るときは、[for_each](for-each.md)を使います。

## よく使う関数 { #functions }

`関数名(引数)` の形で使います。Terraformでは、自分で関数を定義することはできず、用意された関数を使います。

結果が `tolist([...])` や `toset([...])` と出ることがあります。リストやセットという型を表しているだけなので、`[...]` の中を見てください。

**文字列**

| 式 | 結果 | できること |
| --- | --- | --- |
| `upper("web")` | `"WEB"` | 大文字にする |
| `replace("my_app", "_", "-")` | `"my-app"` | 置き換える |
| `format("web-%02d", 3)` | `"web-03"` | 桁をそろえて埋め込む |
| `join(", ", ["a", "b"])` | `"a, b"` | リストを1つの文字列にする |
| `split("-", "us-central1-a")` | `us`、`central1`、`a` のリスト | 文字列を分ける |

**リストとマップ**

| 式 | 結果 | できること |
| --- | --- | --- |
| `keys(var.servers)` | `batch`、`db`、`web` のリスト | キーだけを取り出す |
| `sum(values(var.servers))` | `4` | 値だけを取り出して合計する |
| `contains(local.zones, "us-central1-a")` | `true` | 入っているかを調べる |
| `concat(["a"], ["b", "c"])` | `a`、`b`、`c` のリスト | リストをつなげる |
| `merge(var.servers, { web = 3, api = 1 })` | `web` が3になり、`api` が増えたマップ | マップを重ねる。同じキーは**後ろが勝つ** |
| `lookup(var.servers, "api", 0)` | `0` | キーがなければ、代わりの値を使う |
| `toset(["a", "b", "a"])` | `a`、`b` のセット | 重複をなくす。`for_each` に渡すときに使う |

**そのほか**

| 式 | 結果 | できること |
| --- | --- | --- |
| `cidrsubnet("10.0.0.0/16", 8, 1)` | `"10.0.1.0/24"` | ネットワークの範囲を分ける |
| `type(var.servers)` | `map(number)` | 型を調べる（`console` だけで使える） |

全部の関数は、[公式の一覧](https://developer.hashicorp.com/terraform/language/functions)にあります。例が載っているので、`console` に貼り付けて試せます。

## 練習 { #practice }

次の値を作る式を考えて、`console` で確かめてみましょう。

1. `"台数は4台"`（`4` は `var.servers` の合計）
2. `var.servers` のうち、2台以上のものだけのマップ

??? success "答えの例"

    ```text
    > "台数は${sum(values(var.servers))}台"
    "台数は4台"
    > { for role, n in var.servers : role => n if n > 1 }
    {
      "web" = 2
    }
    ```

## 片付ける { #cleanup }

何も作っていないので、`terraform destroy` はいりません。フォルダがいらなければ、中身を確かめてから消してください。

## よくあるつまずき { #troubleshooting }

| 症状 | よくある原因 | 対処 |
| --- | --- | --- |
| `Invalid reference` | `upper(web)` のように、文字列を `"` で囲んでいない | `upper("web")` と書く |
| `Call to unknown function` | 関数名の書き間違い | `Did you mean "upper"?` のような候補を見る |
| `Extra characters after expression` | `x = 1` のように、代入しようとした | `console` で打てるのは式だけ。値に名前を付けるなら、`main.tf` の `locals` に書く |
| `Invalid index` | ない番号やキーを指定した | `length(...)` や `keys(...)` で確かめる |
| `(known after apply)` と出る | 値の決まっていない変数や、まだ作っていないリソースを見ている | 変数なら `-var` で値を渡す |

次は、[同じものを複数作る](for-each.md)方法を見てみましょう。
