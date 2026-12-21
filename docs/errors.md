# エラーメッセージの読み方

エラーが出るのは、普通のことです。Terraformのエラーには、**どこが、なぜだめなのか**が書いてあります。このページでは、わざと間違えて、エラーを読んで直す練習をします。

ランダムな名前を作るだけなので、**課金の設定も認証もいりません。** 所要時間は20分程度です。[課金なしで試す](tutorial-local.md)と[HCLの基本](hcl.md)を先に読んでおいてください。

## エラーの形を知る { #anatomy }

Terraformのエラーは、ほとんどが同じ形をしています。

```text
Error: Unsupported argument

  on main.tf line 19, in resource "random_pet" "name":
  19:   lenght = var.words

An argument named "lenght" is not expected here. Did you mean "length"?
```

| 見る順番 | 場所 | わかること |
| --- | --- | --- |
| 1 | `Error:` の行 | 何が起きたか（ここでは「使えない引数」） |
| 2 | `on ファイル名 line 番号` | **どこを見ればよいか** |
| 3 | 最後の文 | なぜだめか、どう直すか。`Did you mean` は「もしかして」の候補 |

`Cycle` のように、2の行が出ないエラーもあります。実際の画面では、左側に枠線が付きます。エラーを検索するときは、`Error:` の行を、自分で付けた名前を除いて貼り付けると見つかりやすくなります。

## 準備する { #prepare }

```bash
mkdir -p ~/tf-errors && cd ~/tf-errors
```

次の内容を `main.tf` という名前で保存します。これは正しいコードです。

```hcl
terraform {
  required_version = ">= 1.0"

  required_providers {
    random = {
      source  = "hashicorp/random"
      version = "~> 3.0"
    }
  }
}

variable "words" {
  description = "名前に使う単語の数"
  type        = number
  default     = 2
}

resource "random_pet" "name" {
  length = var.words
}

output "pet_name" {
  description = "決まった名前"
  value       = random_pet.name.id
}
```

```bash
terraform init
terraform validate
cp main.tf main.tf.ok
```

`Success! The configuration is valid.` と出れば、準備は完了です。最後の行で、正しいコードを控えておきます。練習のあとは、毎回 `cp main.tf.ok main.tf` で元に戻してください。同じファイルは[examples/errors](https://github.com/atinfinity/terraform-intro/tree/main/examples/errors)にもあります。

`terraform validate` は、何も作らずに文法や名前を確かめるコマンドです。間違いを探すときは、`plan` より速く終わります。

## 練習1：ないものを参照する { #reference }

いちばん下の `random_pet.name.id` を、`random_pet.nama.id` に書き換えて、`terraform validate` を実行します。

```text
Error: Reference to undeclared resource

  on main.tf line 24, in output "pet_name":
  24:   value       = random_pet.nama.id

A managed resource "random_pet" "nama" has not been declared in the root
module.
```

「`nama` という名前の `random_pet` は、どこにも書かれていない」という意味です。このエラーでは、**参照する側**（24行目）が表示されます。直すのは24行目か、名前を付けた `resource` の行の、どちらか間違っているほうです。

## 練習2：かっこを閉じ忘れる { #brace }

`cp main.tf.ok main.tf` で戻してから、`resource` ブロックの最後の `}` を消します。

```text
Error: Unclosed configuration block

  on main.tf line 18, in resource "random_pet" "name":
  18: resource "random_pet" "name" {

There is no closing brace for this block before the end of the file. This may
be caused by incorrect brace nesting elsewhere in this file.
```

18行目は、閉じていないブロックが**始まる**行です。`}` が足りないのは、その先のどこかです。`terraform fmt` を普段から使って字下げをそろえておくと、ずれた場所が目で見つけやすくなります。

## 練習3：引用符を閉じ忘れる { #quote }

元に戻してから、`"決まった名前"` の終わりの `"` を消します。1文字の間違いなのに、エラーが**5つ**も出ます（下は一部です）。

```text
Error: Missing required argument

  on main.tf line 22, in output "pet_name":
  22: output "pet_name" {

The argument "value" is required, but no definition was found.

Error: Invalid multi-line string

  on main.tf line 23, in output "pet_name":
  23:   description = "決まった名前
  24:   value       = random_pet.name.id

Quoted strings may not be split over multiple lines. ...
```

最初のエラーは「`value` がない」ですが、`value` はちゃんと書いてあります。閉じていない文字列に、次の行まで飲み込まれたためです。

!!! tip "エラーがたくさん出ても、あわてない"

    1つの間違いから、いくつもエラーが出ることがあります。心当たりのあるものを**1つ直したら、もう一度実行**しましょう。残りもまとめて消えることがよくあります。`string` や `brace`（かっこ）という言葉のあるエラーは、ほかのエラーの原因になりやすいので、先に見ます。

## 練習4：型が違う { #type }

元に戻してから、変数 `words` の `default` を、`2` から `"two"` に書き換えます。

```text
Error: Invalid default value for variable

  on main.tf line 15, in variable "words":
  15:   default     = "two"

This default value is not compatible with the variable's type constraint: a
number is required.
```

最後の `a number is required` が答えです。数値が必要な場所に、文字列を書いています。

## 練習5：applyで初めてわかる間違い { #apply }

元に戻してから、次の内容を `dice.tf` という名前で保存します。サイコロの目を決めるつもりで、最小と最大を逆にしてしまったコードです。

```hcl
resource "random_integer" "dice" {
  min = 10
  max = 6
}
```

```bash
terraform validate
terraform plan
```

`validate` は `Success!`、`plan` も `Plan: 2 to add` となり、問題なく見えます。ところが、`terraform apply` で `yes` と入力すると、エラーになります。

```text
random_pet.name: Creation complete after 0s [id=clever-stag]

Error: Create Random Integer Error

  with random_integer.dice,
  on dice.tf line 1, in resource "random_integer" "dice":
   1: resource "random_integer" "dice" {

The minimum (minVal) value needs to be smaller than or equal to maximum
(maxVal) value.
```

ここで大切なのは、**エラーの前に作られたものは、そのまま残っている**ことです。自動では元に戻りません。

```bash
terraform state list
```

```text
random_pet.name
```

`min` を `1` に直して、もう一度 `terraform apply` を実行します。今度は、残りの1つだけが作られます。

```text
Plan: 1 to add, 0 to change, 0 to destroy.
```

クラウドでも同じです。途中で失敗しても、全部を消してやり直す必要はありません。原因を直して、もう一度 `plan` から始めましょう。

## どの段階で見つかるか { #phase }

| 段階 | 見つかる間違いの例 | 実物への影響 |
| --- | --- | --- |
| `init` | プロバイダの名前やバージョン | なし |
| `validate` | かっこ、引数の名前、型、ないものへの参照 | なし |
| `plan` | 渡した変数の値、認証（Google Cloudの場合） | なし |
| `apply` | 権限不足、名前の重複など、実際に頼んで初めてわかるもの | **途中まで作られることがある** |

## Google Cloudのエラーを読む { #cloud }

`apply` では、Google Cloudが返したエラーがそのまま表示されることがあります。番号で、おおよその原因がわかります。

| 番号 | 意味 | まず確かめること |
| --- | --- | --- |
| `400` | 頼み方がおかしい | 引数の値。リージョン名やマシンタイプの書き間違い |
| `403` | 許可されていない | 権限、APIの有効化、課金の設定。どれかは、続く文に書かれている |
| `404` | 見つからない | プロジェクトID、名前、リージョン |
| `409` | ぶつかっている | 同じ名前のものが、すでにないか |

このページは課金なしで試すので、この表のエラーは出てきません。具体的な対処は、[最初のバケットを作る](tutorial-first-bucket.md#troubleshooting)など、各ページの「よくあるつまずき」にあります。

## それでもわからないとき { #more }

1. **直前に変えたところを戻す**：動いていたときとの違いを、`git diff` で確かめる
2. **半分に減らす**：関係のなさそうなブロックをコメントにして、`terraform validate` でエラーが消えるか見る。コメントにしたまま `apply` すると、そのリソースは消えるので注意する
3. **公式ドキュメントで引数を確かめる**：[プロバイダのドキュメント](https://registry.terraform.io/browse/providers)で、リソースの種類を検索する
4. **詳しい記録を出す**：`TF_LOG=DEBUG terraform plan` のように実行する

!!! warning "エラーや記録を、そのまま貼らない"

    人に聞くときやAIに渡すときは、プロジェクトID、メールアドレス、パスワードなどが入っていないかを確かめ、伏せてから貼ってください。`TF_LOG` の記録には、特に多くの情報が入ります。

## 片付ける { #cleanup }

```bash
terraform destroy
```

`Plan: 0 to add, 0 to change, 2 to destroy.` を確かめて、`yes` と入力します。

## よく見るエラーの早見表 { #troubleshooting }

| エラー | 意味 | 対処 |
| --- | --- | --- |
| `Missing required provider` | プロバイダがまだ入っていない | `terraform init` を実行する |
| `Inconsistent dependency lock file` | `init` のあとに、使うプロバイダが変わった。または `init` をしていない | `terraform init` を実行する |
| `Unsupported argument` | その引数はない | つづりを確かめる。合っていれば、公式ドキュメントで引数を調べる |
| `Unsupported attribute` | そのリソースに、その値はない | 公式ドキュメントで、取り出せる値を調べる |
| `Reference to undeclared input variable` | 変数を定義していない | `variable` ブロックを足すか、つづりを直す |
| `Invalid resource type` | その種類のリソースはない | `Did you mean` の候補を見る |
| `Duplicate resource` | 同じ種類で同じ名前のブロックが2つある | どちらかの名前を変える |
| `Variables not allowed` | 値を書く場所に、ただの単語がある | 文字列なら `"` で囲む |
| `Cycle` | お互いを参照していて、順番が決まらない | 表示されたリソースの、片方の参照をなくす |

次は、[状態ファイル](state.md)で、Terraformの記録がどう扱われるかを見てみましょう。
