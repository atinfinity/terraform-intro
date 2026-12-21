# モジュール

同じような設定を何度も書いていると、直すときに全部を直すことになります。**モジュール**は、リソースのまとまりに入口と出口を付けて、部品として使い回すしくみです。

プログラムの関数に似ています。[HCLの基本](hcl.md)で見た書き方が、そのまま使えます。

| 関数 | モジュール |
| --- | --- |
| 引数 | 入力変数（`variable`） |
| 処理の中身 | リソース（`resource`） |
| 戻り値 | 出力（`output`） |
| 呼び出し | `module` ブロック |

実は、これまで `terraform apply` を実行してきたフォルダも、モジュールの1つです。実行するフォルダを**ルートモジュール**、そこから呼び出されるものを**子モジュール**と呼びます。

<figure markdown="span">
  ![main.tfのmodule "images" とmodule "logs" が、同じmodules/bucketモジュールに別々の値を渡し、設定の異なる2つのバケットができる図。呼び出す側はmodule.images.urlのように出力を受け取る](images/modules.png){ .diagram }
  <figcaption>部品は1つ。渡す値を変えて、2つのバケットを作る</figcaption>
</figure>

## 作るもの { #goal }

自作のモジュールで2つ、公開されているモジュールで1つ、合計3つの空のバケット（`PROJECT_ID-tf-mod-用途`）を作り、最後に消します。ファイルは置かないので、保存の料金はかかりません。操作の回数も、ほかで使い切っていなければ無料枠に収まります。

コードの全体は[examples/modules](https://github.com/atinfinity/terraform-intro/tree/main/examples/modules)にあります。先に[最初のバケットを作る](tutorial-first-bucket.md)チュートリアルを済ませておいてください。

## モジュールを作る { #create }

### フォルダ構成 { #layout }

モジュールは、`.tf` ファイルを入れた1つのフォルダです。呼び出す側のフォルダの中に、`modules/モジュール名/` を作って置くのが一般的です。

```text
tf-modules/
├── main.tf          … 呼び出す側（ルートモジュール）
├── registry.tf      … あとで足す
└── modules/
    └── bucket/      … 自作のモジュール
        ├── versions.tf
        ├── variables.tf
        ├── main.tf
        └── outputs.tf
```

```bash
mkdir -p ~/tf-modules/modules/bucket && cd ~/tf-modules
```

ここからの4つのファイルは、`modules/bucket/` の中に保存します。

### 入力変数 { #inputs }

`modules/bucket/variables.tf` には、呼び出すたびに変えたい値を書きます。`default` のない `name` は必須で、ほかは省略できます。

```hcl
variable "name" {
  description = "バケットの名前（世界で一意）"
  type        = string
}

variable "location" {
  description = "バケットを作る場所"
  type        = string
  default     = "US-CENTRAL1"
}

variable "versioning" {
  description = "上書きや削除の前の版を残すか"
  type        = bool
  default     = false
}
```

### リソース { #resources }

`modules/bucket/main.tf` には、作るものを書きます。

```hcl
resource "google_storage_bucket" "this" {
  name     = var.name
  location = var.location

  # 公開を防ぐ設定は、呼び出す側から変えられないようにする
  uniform_bucket_level_access = true
  public_access_prevention    = "enforced"

  versioning {
    enabled = var.versioning
  }
}
```

全部を変数にする必要はありません。**いつも同じにしたい設定は、直接書きます。** この例では、どのバケットも必ず非公開になります。

### 出力 { #outputs }

`modules/bucket/outputs.tf` には、呼び出す側に渡す値を書きます。呼び出す側からは、モジュールの中のリソースを直接参照できません。必要な値は `output` にしておきます。

```hcl
output "url" {
  description = "バケットのURL"
  value       = google_storage_bucket.this.url
}
```

### 必要なプロバイダ { #providers }

`modules/bucket/versions.tf` には、必要なプロバイダを書きます。

```hcl
terraform {
  required_providers {
    google = {
      source  = "hashicorp/google"
      version = ">= 8.0"
    }
  }
}
```

モジュールには「8.0以上」のように下限だけを書き、上限は呼び出す側で決めます。`provider "google"` のブロックは、モジュールには書きません。呼び出す側の設定が引き継がれます。

## 2回呼び出す { #call }

`tf-modules/` の直下に、`main.tf` を作ります。

```hcl
terraform {
  required_version = ">= 1.3"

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

# ---- 自作モジュールを2回呼び出す ----
module "images" {
  source = "./modules/bucket"

  name       = "${var.project_id}-tf-mod-images"
  versioning = true
}

module "logs" {
  source = "./modules/bucket"

  name = "${var.project_id}-tf-mod-logs"
}

# ---- モジュールの出力を、画面に出す ----
output "bucket_urls" {
  description = "用途ごとのバケットのURL"
  value = {
    images = module.images.url
    logs   = module.logs.url
  }
}
```

| 書き方 | 意味 |
| --- | --- |
| `module "images"` | 呼び出しに付ける名前。コードの中だけで使う |
| `source` | モジュールの場所。同じフォルダの中なら `./` で始める |
| `name`、`versioning` | モジュールの入力変数に渡す値 |
| `module.images.url` | モジュールの出力 `url` を受け取る |

`terraform output` で見られるのは、ルートモジュールの出力だけです。そのため、モジュールの出力を、呼び出す側でもう一度 `output` にしています。

### 実行する { #run }

```bash
export TF_VAR_project_id=$(gcloud config get project)
echo "$TF_VAR_project_id"   # 自分のプロジェクトIDが出ることを確かめる

terraform init
terraform plan
```

`echo` で何も出ない、または別のプロジェクトIDが出たら、[プロジェクトの設定](setup.md#gcloud)からやり直してください。

`plan` の最後に `Plan: 2 to add, 0 to change, 0 to destroy.` と出ることを確かめて、反映します。

```bash
terraform apply
terraform state list
```

```text
module.images.google_storage_bucket.this
module.logs.google_storage_bucket.this
```

`module.呼び出しの名前.` が前に付くので、同じモジュールを何度呼び出しても区別できます。数が多いときは、`module` ブロックでも[for_each](hcl.md#for-each)を使えます。

## 公開モジュールを使う { #registry }

[Terraform Registry](https://registry.terraform.io/browse/modules)では、プロバイダのほかに、公開されたモジュールも探せます。ここでは、Google Cloudの公式ドキュメントの例にも出てくる `terraform-google-modules` の中から、[バケット用のモジュール](https://registry.terraform.io/modules/terraform-google-modules/cloud-storage/google/12.4.1/submodules/simple_bucket)を使います。

Cloud Shellを開き直した場合は、先に[プロジェクトの設定](setup.md#gcloud)をやり直し、次を実行してください。

```bash
cd ~/tf-modules
export TF_VAR_project_id=$(gcloud config get project)
```

次のコードを `registry.tf` という名前で、`main.tf` と同じ場所に保存します。

```hcl
# ---- 公開モジュールを、バージョンを固定して呼び出す ----
module "archive" {
  source  = "terraform-google-modules/cloud-storage/google//modules/simple_bucket"
  version = "12.4.1"

  project_id               = var.project_id
  name                     = "${var.project_id}-tf-mod-archive"
  location                 = "US-CENTRAL1"
  public_access_prevention = "enforced"
}
```

`source` は `公開者/モジュール名/プロバイダ` の形です。`//` の後ろは、その中のサブフォルダを指します。渡せる値は、Registryのページの「Inputs」で調べます。

### 追加したらinit { #init }

このまま `terraform plan` を実行すると、`Module not installed` というエラーになります。`module` ブロックを足したあとは、もう一度 `init` が必要です。

```bash
terraform init
terraform plan
```

`init` が、モジュールを `.terraform/modules/` にダウンロードします。このモジュールは中で別のモジュールも呼ぶため、暗号鍵用のモジュールも一緒に入ります。今回の設定では、鍵は作られません。

`Plan: 1 to add, 0 to change, 0 to destroy.` と出たら、`terraform apply` で反映します。

| したこと | `init` |
| --- | --- |
| `module` ブロックを足した（自作でも公開でも） | 必要 |
| `source` や `version` を変えた | 必要 |
| 自作モジュールの中の、変数やリソースを直した | 不要（新しいプロバイダや `module` ブロックを足したときは必要） |

### バージョンを固定する { #version }

`version` を省くと、ダウンロードするときの最新版が入ります。別のPCで `init` したときに違う版が入り、思わぬ変更や作り直しが起きかねません。

| 書き方 | 使われる版 |
| --- | --- |
| `"12.4.1"` | 12.4.1だけ |
| `"~> 12.4"` | 12.4.0以上、13.0.0未満 |

外部のモジュールは、`"12.4.1"` のように**1つの版に固定する**と確実です。ロックファイル（`.terraform.lock.hcl`）が記録するのはプロバイダの版だけで、**モジュールの版は記録しません**。なお、固定されるのは指定したモジュールだけです。その中で呼ばれる別のモジュールの版までは固定されません。

版を上げるときは、変更履歴を読んで `version` を書き換えます。そのあと `terraform init` と `terraform plan` を実行し、`-` や `-/+` がないかを確かめます。

!!! warning "使う前に中身を見る"

    公開モジュールは、誰でも公開できます。Registryのページからソースコードを開き、公開者、更新の時期、何が作られるかを確かめましょう。初期値が自分に合うとも限りません。今回のモジュールも、公開を防ぐ設定は初期値では `enforced` でないため、自分で指定しています。また、上書きや削除の前の版を残すバージョニングは、初期値で有効です。

`version` は、Registryのモジュールでだけ使えます。`./` で始まる自作モジュールには書けません。

## モジュールにしないほうがよい場合 { #when-not }

モジュールを使うと、コードを読むときに行き来するファイルが増えます。迷ったら、まずそのまま書きましょう。

| 場面 | どうするか |
| --- | --- |
| 1か所でしか使わない | `resource` をそのまま書く。長いだけなら、ファイルを分ける |
| 1つのリソースを包むだけで、決まりごとも足していない | `resource` を直接使う。モジュール名がリソース名と同じになるなら、その合図 |
| 名前だけが違う、同じリソースを並べたい | `for_each` で足りる |
| 呼び出すたびに違う設定が必要で、変数が増え続ける | 無理にまとめず、別々に書く |

このページの `bucket` も、リソースは1つだけです。書き方を学ぶための小さな例で、「必ず非公開にする」という決まりがなければ、モジュールにする理由はほとんどありません。実際には、「バケット、その権限、通知の設定」のように、**いつも一緒に作る組み合わせ**が向いています。

!!! warning "あとからモジュールに移すと、作り直しになることがある"

    作成済みのリソースのコードをモジュールの中に移すと、Terraformの中での呼び名が変わります。そのままでは「古いものを消して、新しく作る」という差分になります。`moved` ブロックで、移動したことを伝えられます。くわしくは、[movedで名前を変える](refactoring.md#moved)で扱います。

開発用と本番用で同じモジュールを呼び、値だけを変える使い方もあります。これは、[環境の分け方](environments.md)で扱います。

## 片付ける { #cleanup }

Cloud Shellを開き直した場合は、先に[プロジェクトの設定](setup.md#gcloud)をやり直してください。

```bash
cd ~/tf-modules
export TF_VAR_project_id=$(gcloud config get project)
echo "$TF_VAR_project_id"   # apply したときと同じプロジェクトIDか確かめる

terraform destroy
```

`Plan: 0 to add, 0 to change, 3 to destroy.` と出て、消えるのが `tf-mod-` の付く3つのバケットだけであることを確かめます。よければ `yes` と入力します。公開モジュールを試していなければ、2つです。`Module not installed` と出たら、`terraform init` を実行してからやり直します。

```bash
terraform state list   # 何も出なければよい
gcloud storage ls      # tf-mod- の付くバケットがなければよい
```

!!! danger "moduleブロックを消すと、中身も消える"

    `module` ブロックをコードから消して `apply` すると、そのモジュールで作ったリソースが**すべて**消えます。ブロックを消したときも、`plan` をよく見てください。

## よくあるつまずき { #troubleshooting }

| 症状 | よくある原因 | 対処 |
| --- | --- | --- |
| `Module not installed`、`Module source has changed`、`Module version requirements have changed` | `module` ブロックを足した、または `source` や `version` を変えたあと、`init` していない | `terraform init` を実行する |
| `Unreadable module directory` | `source` のパスが違う | `./modules/bucket` と、実際のフォルダを見比べる |
| `Missing required argument` | `default` のない変数に、値を渡していない | `module` ブロックに、足りない引数を書く |
| `Unsupported argument` | モジュールにない変数名を書いた | モジュールの `variables.tf`、またはRegistryの「Inputs」を確かめる |
| `Unsupported attribute` | モジュールの `output` にない値を参照した | モジュールの `outputs.tf` に足す |
| `TF_VAR_name` を設定しても、モジュールに届かない | 環境変数や `tfvars` は、ルートモジュールの変数にだけ届く | ルートで変数を定義し、`module` ブロックで渡す |
| `Error 409` で作れない | 同じ名前のバケットがすでにある | ぶつかった名前だけを変える（例：`tf-mod-images` → `tf-mod-images-2`） |
