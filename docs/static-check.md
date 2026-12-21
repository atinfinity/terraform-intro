# 静的チェック：TFLintとTrivy

**静的チェック**は、コードを動かさずに読むだけで、間違いや危ない設定を見つけるしくみです。このページでは、よく使われる2つの道具を試します。

| 道具 | 得意なこと | このページで見つけるもの |
| --- | --- | --- |
| [TFLint](https://github.com/terraform-linters/tflint) | 間違った値や、使っていないコード | ないマシンタイプ、使っていない変数 |
| [Trivy](https://trivy.dev/) | **危ない設定** | 全世界に公開されたバケット、誰でも接続を試せるSSH |

Google Cloudには接続しないので、**課金の設定も認証もいりません。** 所要時間は20〜30分程度です。[HCLの基本](hcl.md)を先に読んでおいてください。Terraform本体がなくても試せます。

## ステップ1：道具を入れる { #install }

!!! warning "入手先とバージョンを確かめる"

    2026年3月に、Trivyの配布元が一時的に乗っ取られ、認証情報を盗むプログラムが混ざった版が配られました（[公式の告知](https://github.com/aquasecurity/trivy/security/advisories/GHSA-69fq-xp46-6x23)）。今は取り除かれています。どんな道具でも、公式の手順で入れ、**バージョンを決めて**使いましょう。

=== "Cloud Shell / Linux / WSL"

    x86_64（amd64）用です。`sha256sum` で、ファイルが途中で壊れたり、すり替わったりしていないかを確かめます。

    ```bash
    mkdir -p ~/bin ~/tf-tools && cd ~/tf-tools
    curl -fsSLO https://github.com/terraform-linters/tflint/releases/download/v0.66.0/tflint_linux_amd64.zip
    curl -fsSLO https://github.com/aquasecurity/trivy/releases/download/v0.77.0/trivy_0.77.0_Linux-64bit.tar.gz

    sha256sum --check <<'EOF'
    22be11cadc25cd02401e94c0ccc91aa63467debb8485c2a755d98f4c0a9d1e2e  tflint_linux_amd64.zip
    c9504e6ff8184b91e8e7266c84ad8538f76347f1e5488e07cb083855883cd9a6  trivy_0.77.0_Linux-64bit.tar.gz
    EOF
    ```

    2つとも `OK` と出たら、続けます。`FAILED` と出たら、使わずに消してください。

    ```bash
    unzip -o tflint_linux_amd64.zip -d ~/bin
    tar -xzf trivy_0.77.0_Linux-64bit.tar.gz -C ~/bin trivy
    export PATH="$HOME/bin:$PATH"
    ```

=== "macOS"

    [Homebrew](https://brew.sh/)で入れます。TFLintは、開発元が用意した配布場所（tap）から入れます。

    ```bash
    brew install --cask terraform-linters/tap/tflint
    brew install trivy
    ```

    Homebrewでは最新版が入るので、表示がこのページと少し違うことがあります。

```bash
tflint --version
trivy --version
```

## ステップ2：問題のあるコードを用意する { #code }

```bash
mkdir -p ~/tf-static && cd ~/tf-static
```

次の内容を `main.tf` という名前で保存します。わざと問題を4つ入れてあります。先に自分で探してみてください。

!!! danger "このコードは apply しない"

    チェックを試すためだけの、危ない設定が入ったコードです。

```hcl
terraform {
  required_version = ">= 1.0"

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

variable "zone" {
  description = "VMを置くゾーン"
  type        = string
  default     = "us-central1-a"
}

provider "google" {
  project = var.project_id
  region  = "us-central1"
}

# ---- VM ----
resource "google_compute_instance" "web" {
  name         = "web"
  machine_type = "e2-micr0"
  zone         = "us-central1-a"

  boot_disk {
    initialize_params {
      image = "debian-cloud/debian-12"
    }
  }

  network_interface {
    network = "default"
  }
}

# ---- VMにSSHでつなぐための許可 ----
resource "google_compute_firewall" "ssh" {
  name    = "allow-ssh"
  network = "default"

  allow {
    protocol = "tcp"
    ports    = ["22"]
  }

  source_ranges = ["0.0.0.0/0"]
}

# ---- 社内の資料を置くバケット ----
resource "google_storage_bucket" "docs" {
  name     = "${var.project_id}-docs"
  location = "US-CENTRAL1"

  uniform_bucket_level_access = true
}

resource "google_storage_bucket_iam_member" "docs" {
  bucket = google_storage_bucket.docs.name
  role   = "roles/storage.objectViewer"
  member = "allUsers"
}
```

このコードは文法としては正しいので、`terraform validate` では `Success!` になります。

## ステップ3：TFLintで確かめる { #tflint }

設定ファイルを、`.tflint.hcl` という名前で保存します。先頭の `.` を忘れないでください。

```hcl
plugin "terraform" {
  enabled = true
  preset  = "recommended"
}

plugin "google" {
  enabled = true
  version = "0.41.0"
  source  = "github.com/terraform-linters/tflint-ruleset-google"
}
```

`plugin "google"` が、Google Cloud用のルールです。`tflint --init` でダウンロードします。

```bash
tflint --init
tflint
```

次のように2つ見つかります（説明ページのURLの行は省略しています）。

```text
2 issue(s) found:

Warning: [Fixable] variable "zone" is declared but not used (terraform_unused_declarations)

  on main.tf line 17:
  17: variable "zone" {

Error: "e2-micr0" is an invalid as machine type (google_compute_instance_invalid_machine_type)

  on main.tf line 31:
  31:   machine_type = "e2-micr0"
```

- `e2-micr0` は、`e2-micro` の最後の文字を数字の `0` と書き間違えたものです。
- 変数 `zone` を用意したのに、VMでは `"us-central1-a"` と直接書いています。

行の最後の `( )` の中が、ルールの名前です。

## ステップ4：Trivyで確かめる { #trivy }

```bash
trivy config --severity HIGH,CRITICAL .
```

`--severity` で、重大なもの（`HIGH` と `CRITICAL`）だけに絞っています。初めて実行するときは、ルールをダウンロードします（下は一部です）。

```text
Failures: 2 (HIGH: 1, CRITICAL: 1)

GCP-0001 (HIGH): Bucket allows public access.
════════════════════════════════════════
...
See https://avd.aquasec.com/misconfig/gcp-0001
────────────────────────────────────────
 main.tf:69
   via main.tf:66-70 (google_storage_bucket_iam_member.docs)
────────────────────────────────────────
  66   resource "google_storage_bucket_iam_member" "docs" {
  67     bucket = google_storage_bucket.docs.name
  68     role   = "roles/storage.objectViewer"
  69 [   member = "allUsers"
  70   }
────────────────────────────────────────


GCP-0027 (CRITICAL): Firewall rule allows unrestricted ingress from any IP address.
════════════════════════════════════════
...
See https://avd.aquasec.com/misconfig/gcp-0027
────────────────────────────────────────
 main.tf:55
   via main.tf:46-56 (google_compute_firewall.ssh)
────────────────────────────────────────
  46   resource "google_compute_firewall" "ssh" {
  47     name    = "allow-ssh"
  48     network = "default"
  49   
  50     allow {
  51       protocol = "tcp"
  52       ports    = ["22"]
  53     }
  54   
  ..   
────────────────────────────────────────
```

| 指摘 | 何が危ないか |
| --- | --- |
| `allUsers` に閲覧の権限 | **ログインしていない人も含めて、誰でも**中のファイルを読める |
| `0.0.0.0/0` からの通信を許可 | インターネットのどこからでも、SSHの接続を試せる |

`[` の付いた行が、原因の場所です。`See` のURLで、説明を読めます。

`--severity` を外すと、「専用の暗号鍵を使っていない」など、軽い指摘も出ます。全部に従う必要はありません。まず重大なものから直しましょう。

## ステップ5：直す { #fix }

`main.tf` の4か所を直します。

| 場所 | 変える前 | 変えたあと |
| --- | --- | --- |
| VMの `machine_type` | `"e2-micr0"` | `"e2-micro"` |
| VMの `zone` | `"us-central1-a"` | `var.zone` |
| ファイアウォールの `source_ranges` | `["0.0.0.0/0"]` | `["35.235.240.0/20"]` |
| バケットの公開 | `google_storage_bucket_iam_member` のブロック | ブロックごと消し、バケットに `public_access_prevention = "enforced"` を足す |

`35.235.240.0/20` は、Google Cloudの中継サービス（IAP）が使う範囲です。IAPを通すと、Google Cloudの権限がある人だけがSSHでつなげます（[公式の説明](https://docs.cloud.google.com/iap/docs/using-tcp-forwarding)）。直したあとの全体は、[examples/static-check/after](https://github.com/atinfinity/terraform-intro/tree/main/examples/static-check/after)にあります。

```bash
tflint
trivy config --severity HIGH,CRITICAL .
```

TFLintは何も表示せず、Trivyは `Misconfigurations` の列が `0` になれば完了です。

!!! warning "defaultネットワークには、別の入口が残っていることがある"

    `default` ネットワークには、どこからでもSSHを許可する `default-allow-ssh` という規則が、最初から入っていることがよくあります。残っていると、このコードを直しても、IAP以外から接続を試せます。実際に使うときは、その規則も消すか、[自分で作ったVPC](tutorial-vpc-vm.md)を使ってください。Trivyは、コードに書かれていない規則には気づけません。

## わかったうえで残すとき { #ignore }

一般公開するWebサイトのバケットのように、指摘されても正しい設定のことがあります。そのときは、**理由を書いて**、その場所だけ除外します。

```hcl
# 公開サイトの画像なので、誰でも読めてよい
#trivy:ignore:GCP-0001
resource "google_storage_bucket_iam_member" "docs" {
```

TFLintでは、問題の行のすぐ上に `# tflint-ignore: ルールの名前` と書きます。ルール全体を切ると、ほかの場所の本当の間違いも見逃すので、できるだけ狭い範囲にします。

## 見つけられないもの { #limits }

指摘が0件でも、安全だと決まったわけではありません。

| 確かめたいこと | 使うもの |
| --- | --- |
| 危ない設定や、値の書き間違い | 静的チェック |
| 自分たちで決めたルール | [terraform test](testing.md) |
| 今ある環境の何が変わるか | `terraform plan` |
| 手で作ったものや最初からあるものの設定、パスワードの使い回しなど、コードにないこと | このページの道具ではわからない |

## GitHub Actionsで動かす { #ci }

`main.tf` と `.tflint.hcl` がリポジトリの一番上にある場合の例です。`.github/workflows/static-check.yml` として保存します。

```yaml
name: Static check

on:
  pull_request:
    branches: [main]

permissions:
  contents: read

env:
  TFLINT_VERSION: "0.66.0"
  TFLINT_SHA256: 22be11cadc25cd02401e94c0ccc91aa63467debb8485c2a755d98f4c0a9d1e2e
  TRIVY_VERSION: "0.77.0"
  TRIVY_SHA256: c9504e6ff8184b91e8e7266c84ad8538f76347f1e5488e07cb083855883cd9a6

jobs:
  check:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v7
        with:
          persist-credentials: false
      - name: Install tools
        run: |
          mkdir -p "$RUNNER_TEMP/bin" && cd "$RUNNER_TEMP"
          curl -fsSL -o tflint.zip "https://github.com/terraform-linters/tflint/releases/download/v${TFLINT_VERSION}/tflint_linux_amd64.zip"
          echo "${TFLINT_SHA256}  tflint.zip" | sha256sum --check
          unzip -q tflint.zip -d bin
          curl -fsSL -o trivy.tar.gz "https://github.com/aquasecurity/trivy/releases/download/v${TRIVY_VERSION}/trivy_${TRIVY_VERSION}_Linux-64bit.tar.gz"
          echo "${TRIVY_SHA256}  trivy.tar.gz" | sha256sum --check
          tar -xzf trivy.tar.gz -C bin trivy
          echo "$RUNNER_TEMP/bin" >> "$GITHUB_PATH"
      - name: TFLint
        run: tflint --init && tflint
        env:
          GITHUB_TOKEN: ${{ github.token }}
      - name: Trivy
        if: ${{ !cancelled() }}
        run: trivy config --severity HIGH,CRITICAL --exit-code 1 .
```

指摘があると、ジョブが失敗します。Trivyは、そのままでは指摘があっても成功になるので、`--exit-code 1` を付けています。`if: ${{ !cancelled() }}` は、TFLintが失敗してもTrivyを動かす指定です。両方の指摘を一度に見られます。

道具は、バージョンとチェックサムを**両方とも**書いて固定しています。中身がすり替わると、チェックで止まります。新しい版に上げるときは、公式のリリースページで2つとも書き換えます。なお、Trivyのルールは実行時にダウンロードされて更新されるので、同じ版でも指摘が増えることがあります。

## 片付ける { #cleanup }

クラウドには何も作っていません。フォルダがいらなければ、中身を確かめてから消してください。

## よくあるつまずき { #troubleshooting }

| 症状 | よくある原因 | 対処 |
| --- | --- | --- |
| `Plugin "google" not found` | `tflint --init` をしていない | `.tflint.hcl` のあるフォルダで `tflint --init` を実行する |
| `tflint --init` が `403 API rate limit exceeded` で失敗する | GitHubからダウンロードできる回数の上限に達した。Cloud Shellや会社のネットワークのように、ほかの人とIPアドレスを共有していると起きやすい | `rate reset in` に出る時間だけ待って、もう一度実行する |
| マシンタイプの間違いが出ない | `.tflint.hcl` がない、名前が違う、または `google` のプラグインを書いていない | `ls -a` で名前を確かめる |
| Trivyが `Variable values were not found` と警告する | `project_id` に値がない | このページではそのままでよい。値によって結果が変わるコードでは、`--tf-vars ファイル名` で渡す |
| `unzip: command not found` | `unzip` が入っていない（WSLなど） | `sudo apt install unzip` で入れる |
| `tflint` や `trivy` が `command not found` | Cloud Shellを開き直して、`PATH` の設定が消えた | `export PATH="$HOME/bin:$PATH"` をもう一度実行する |

次は、[CI/CDでplanとapply](tutorial-cicd.md)に進みましょう。こちらは課金の設定が必要で、[インストールと準備](setup.md)と[状態ファイル](state.md)を済ませていることが前提です。
