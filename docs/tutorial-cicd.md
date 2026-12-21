# チュートリアル：CI/CDでplanとapply

これまでは、自分のターミナルで `terraform apply` を実行しました。チームで使うと、「誰が、どのコードを反映したのか」がわかりにくくなります。そこで今回は、GitHubに置いたコードから自動で実行します。

- **プルリクエスト**（変更の提案）を出すと、`plan` が動く
- `main` ブランチにマージすると、`apply` が動く

このように、確認や反映を自動で行う仕組みを**CI/CD**と呼びます。所要時間は60〜90分程度です。

<figure markdown="span">
  ![プルリクエストを出すとGitHub Actionsが読み取り専用の権限でplanを実行し、人が差分を確認してmainにマージすると、GitHub Actionsがplanをやり直してapplyし、Google Cloudのバケットを作成・変更する流れの図](images/cicd-flow.png){ .diagram }
  <figcaption>差分を見るのも反映するのもGitHub Actions。マージするかどうかは人が決める</figcaption>
</figure>

自動の実行には、GitHubに付いている**GitHub Actions**を使います。実行の手順を書いたファイルを**ワークフロー**と呼びます。

| 作るもの | 名前 | 役割 |
| --- | --- | --- |
| GitHubのリポジトリ | `terraform-cicd`（非公開） | コードとワークフローを置く |
| 状態ファイル用のバケット | `PROJECT_ID-tf-cicd-state` | [状態ファイル](state.md#remote)を共有する |
| サービスアカウント | `tf-cicd-plan`、`tf-cicd-apply` | `plan` 用と `apply` 用。権限を分ける |
| カスタムロール | `tfCicdBucketEditor` | `apply` 用の、必要最小限の権限 |
| Workload Identityプール | `github-tf-cicd` | GitHubからの認証の入口 |
| Terraformで作るバケット | `PROJECT_ID-tf-cicd` | CI/CDで作る、空のバケット |

!!! note "料金"

    Google Cloud側は、小さな状態ファイルを置くだけなので、ほぼ無料です。GitHub Freeでは、非公開リポジトリのGitHub Actionsに毎月12ドル分の無料枠があります。標準のLinuxの実行環境は1分0.006ドルなので、このチュートリアルなら枠に収まります。

!!! warning "始める前に"

    [インストールと準備](setup.md)と[状態ファイル](state.md)を済ませ、GitHubのアカウントを用意してください。Google Cloudは、自分がオーナーの**練習用プロジェクト**を使います。サービスアカウントやロールを作る権限が必要です。

## ステップ1：GitHubにリポジトリを作る { #repo }

GitHubの[リポジトリを作る画面](https://github.com/new)で、次のように設定します。

| 項目 | 設定 |
| --- | --- |
| Repository name | `terraform-cicd` |
| 公開範囲 | **Private**（非公開） |
| README | 追加する |
| .gitignore | `Terraform` のテンプレートを選ぶ |

既定のブランチが `main` になっていることを確かめます。`.gitignore` のテンプレートで、状態ファイルや `*.tfvars` を誤って入れることを防げます。

## ステップ2：変数とコードを用意する { #prepare }

ここから、Cloud Shellなど、いつものターミナルで進めます。最初に変数を設定します。

```bash
mkdir -p ~/tf-cicd && cd ~/tf-cicd

# PROJECT_ID は自分のプロジェクトIDに置き換える
gcloud config set project PROJECT_ID

export TF_VAR_project_id=$(gcloud config get project)
export PATH="$HOME/bin:$PATH"   # Terraformを自分で入れた場合に必要
STATE_BUCKET="${TF_VAR_project_id}-tf-cicd-state"
PLAN_SA="tf-cicd-plan@${TF_VAR_project_id}.iam.gserviceaccount.com"
APPLY_SA="tf-cicd-apply@${TF_VAR_project_id}.iam.gserviceaccount.com"
ROLE_ID=tfCicdBucketEditor
POOL_ID=github-tf-cicd
gcloud services enable cloudresourcemanager.googleapis.com   # プロジェクトの情報を調べるAPI
PROJECT_NUMBER=$(gcloud projects describe "$TF_VAR_project_id" --format='value(projectNumber)')
POOL_NAME="projects/${PROJECT_NUMBER}/locations/global/workloadIdentityPools/${POOL_ID}"
echo "$TF_VAR_project_id / $PROJECT_NUMBER"   # プロジェクトIDと番号が出ればよい
```

どちらかが空なら、先に進まず[プロジェクトの設定](setup.md#gcloud)を見直してください。

!!! warning "Cloud Shellを開き直したら、このブロックを実行し直す"

    変数もプロジェクトの設定も、新しいセッションでは消えます。続きを始める前に、`PROJECT_ID` を置き換えて、上のブロックをもう一度実行してください。ステップ4の途中なら、[`GITHUB_REPO` と `GITHUB_OWNER_ID`](#owner-id)も設定し直します。

使うAPIを有効にします。

```bash
gcloud services enable \
  storage.googleapis.com \
  iam.googleapis.com \
  iamcredentials.googleapis.com \
  sts.googleapis.com
```

次の内容を、`~/tf-cicd/main.tf` に保存します。

```hcl
# ---- Terraform本体とプロバイダのバージョン ----
terraform {
  required_version = ">= 1.0"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 8.0" # 8.x の最新を使い、9.0 には上げない
    }
  }

  # ---- 状態ファイルの置き場所。バケット名は init のときに渡す ----
  backend "gcs" {
    prefix = "cicd"
  }
}

# ---- 入力：プロジェクトIDは変数で受け取る ----
variable "project_id" {
  description = "リソースを作るプロジェクトのID"
  type        = string
}

# ---- どのプロジェクト・リージョンを操作するか ----
provider "google" {
  project = var.project_id
  region  = "us-central1"
}

# ---- CI/CDで作るバケット ----
resource "google_storage_bucket" "app" {
  name     = "${var.project_id}-tf-cicd" # バケット名は世界で一意にする
  location = "US-CENTRAL1"

  uniform_bucket_level_access = true
  public_access_prevention    = "enforced"
}

# ---- 出力：作ったあとに知りたい値 ----
output "bucket_url" {
  description = "作ったバケットのURL"
  value       = google_storage_bucket.app.url
}
```

状態ファイル用のバケットを作り、`init` します。

```bash
# インターネットに公開できない設定で作る
gcloud storage buckets create "gs://${STATE_BUCKET}" \
  --location=us-central1 \
  --uniform-bucket-level-access \
  --public-access-prevention

# 前の状態に戻せるように、バージョニングを有効にする
gcloud storage buckets update "gs://${STATE_BUCKET}" --versioning

terraform init -backend-config="bucket=${STATE_BUCKET}"
terraform fmt
terraform validate
gcloud storage ls "gs://${STATE_BUCKET}/cicd/"   # default.tfstate があればよい
```

ここではまだ `apply` しません。この `init` で、次の2つができます。どちらも、あとで必要です。

- **空の状態ファイル**：`plan` 用のサービスアカウントは書き込めないので、先に作っておく
- **`.terraform.lock.hcl`**：プロバイダのバージョンの記録。GitHubに入れて、CI/CDでも同じものを使う

!!! note "手元のPCで進めるとき"

    GitHub ActionsはLinuxで動きます。macOSやWindowsでは、Linux用の記録も足しておきます。

    ```bash
    terraform providers lock -platform=linux_amd64
    ```

## ステップ3：サービスアカウントに権限を付ける { #service-accounts }

**サービスアカウント**は、人ではなくプログラムが使うIDです。`plan` と `apply` では必要な権限が違うので、2つに分けます。

<figure markdown="span">
  ![GitHub Actionsのプルリクエストからはtf-cicd-planだけ、mainへのマージからはtf-cicd-applyだけを、Workload Identity連携を通して使える図。別のリポジトリや別のイベントは、入口の条件で止まる](images/cicd-auth.png){ .diagram }
  <figcaption>入口で条件を確かめ、イベントごとに違うサービスアカウントを使わせる</figcaption>
</figure>

| サービスアカウント | 付けるロール | 付ける場所 | できること |
| --- | --- | --- | --- |
| `tf-cicd-plan` | `roles/storage.objectViewer` | 状態ファイル用のバケット | 状態ファイルを読む |
| `tf-cicd-plan` | `roles/storage.bucketViewer` | プロジェクト | バケットの設定を読む |
| `tf-cicd-apply` | `roles/storage.objectUser` | 状態ファイル用のバケット | 状態ファイルの読み書きとロック |
| `tf-cicd-apply` | カスタムロール | プロジェクト | バケットの作成・設定の変更 |

**カスタムロール**は、必要な権限だけを選んで作るロールです。ここでは `storage.buckets.delete` を入れません。コードの間違いでバケットを消す `apply` が動いても、権限の不足で失敗します。

```bash
# 1. サービスアカウントを2つ作る
gcloud iam service-accounts create tf-cicd-plan --display-name="Terraform plan"
gcloud iam service-accounts create tf-cicd-apply --display-name="Terraform apply"

# 2. バケットを作る・読む・変えるだけのカスタムロールを作る
gcloud iam roles create "$ROLE_ID" \
  --project="$TF_VAR_project_id" \
  --title="Terraform CI/CD bucket editor" \
  --permissions=storage.buckets.create,storage.buckets.get,storage.buckets.update \
  --stage=GA
```

作ったばかりのIDは、使えるまで少し時間がかかります。1分ほど待ってから、ロールを付けます。`does not exist` と出たら、もう少し待って同じコマンドを実行します。

```bash
# 3. plan用：読むだけ
gcloud storage buckets add-iam-policy-binding "gs://${STATE_BUCKET}" \
  --member="serviceAccount:${PLAN_SA}" --role=roles/storage.objectViewer
gcloud projects add-iam-policy-binding "$TF_VAR_project_id" \
  --member="serviceAccount:${PLAN_SA}" --role=roles/storage.bucketViewer \
  --condition=None

# 4. apply用：状態ファイルの読み書きと、バケットの作成・変更
gcloud storage buckets add-iam-policy-binding "gs://${STATE_BUCKET}" \
  --member="serviceAccount:${APPLY_SA}" --role=roles/storage.objectUser
gcloud projects add-iam-policy-binding "$TF_VAR_project_id" \
  --member="serviceAccount:${APPLY_SA}" \
  --role="projects/${TF_VAR_project_id}/roles/${ROLE_ID}" \
  --condition=None
```

!!! note "planでロックを取らない理由"

    `gcs` バックエンドは、バケットに `.tflock` というファイルを作ってロックします。つまり、ロックには書き込みの権限が必要です。権限を読み取りだけにするため、プルリクエストの `plan` には `-lock=false` を付けます。この `plan` は反映に使わないので、`apply` と重なって差分が古くなっても、動かし直せば済みます。`apply` では必ずロックを取ります。

カスタムロールは、プロジェクトの**すべてのバケット**の設定を変えられます。バケット自体は消せなくても、ライフサイクルの設定を変えれば、中のファイルを自動で消すこともできてしまいます。本番のバケットがあるプロジェクトでは試さないでください。

## ステップ4：キーを使わずに認証する { #wif }

GitHub Actionsは、実行のたびに「どのリポジトリの、どのイベントか」を書いた短時間の身分証（**OIDCトークン**）を受け取れます。Google Cloudがこれを確かめ、条件に合えば一時的な認証情報を渡します。この仕組みが**Workload Identity連携**です。漏れると困るサービスアカウントキーを、作る必要も、GitHubに置く必要もありません。

### 自分のGitHubの番号を調べる { #owner-id }

```bash
# GITHUB_USER_NAME は自分のGitHubのユーザー名に置き換える
GITHUB_USER=GITHUB_USER_NAME
curl -fsS "https://api.github.com/users/${GITHUB_USER}" | grep -E '"(login|id)":'
```

表示された `login` と `id` を、次の変数に入れます。Google Cloudは**大文字と小文字を区別する**ので、`login` の表記をそのまま使います。

```bash
# 自分の値に置き換える
GITHUB_REPO="login の値/terraform-cicd"
GITHUB_OWNER_ID="id の数字"
```

### 認証の入口を作る { #provider }

```bash
# 外部のIDを受け入れる入れ物（プール）
gcloud iam workload-identity-pools create "$POOL_ID" \
  --location=global \
  --display-name="GitHub Terraform CI/CD"

# GitHubを信頼する設定（プロバイダ）と、受け入れる条件
gcloud iam workload-identity-pools providers create-oidc github \
  --location=global \
  --workload-identity-pool="$POOL_ID" \
  --issuer-uri="https://token.actions.githubusercontent.com" \
  --attribute-mapping="google.subject=assertion.sub,attribute.event_name=assertion.event_name" \
  --attribute-condition="assertion.repository == '${GITHUB_REPO}' && assertion.repository_owner_id == '${GITHUB_OWNER_ID}' && (assertion.event_name == 'pull_request' || (assertion.event_name == 'push' && assertion.ref == 'refs/heads/main'))"
```

ここでの「プロバイダ」は、Terraformのプロバイダとは別のものです。`--attribute-condition` が入口の条件で、次の3つを**すべて**満たす実行だけを受け入れます。

| 条件 | 防げること |
| --- | --- |
| `repository` が自分のリポジトリ | 世界中のほかのリポジトリから使われること。GitHubの身分証は、発行元のURLが全員同じなので、この条件が欠かせない |
| `repository_owner_id` が自分の番号 | ユーザー名を変えたあとなどに、他人が同じ名前を取って入り込むこと。番号は使い回されない |
| `pull_request` か、`main` への `push` | ほかのブランチへの `push` や、`pull_request_target` など、予定していないイベントから使われること |

!!! note "条件を書き間違えたとき"

    作り直さなくても、変数を正しく設定し直して、次のコマンドで条件だけを直せます。直したあとは、このステップの最後にある `providers describe` で、リポジトリ名と番号が入っているか確かめます。

    ```bash
    gcloud iam workload-identity-pools providers update-oidc github \
      --location=global \
      --workload-identity-pool="$POOL_ID" \
      --attribute-condition="assertion.repository == '${GITHUB_REPO}' && assertion.repository_owner_id == '${GITHUB_OWNER_ID}' && (assertion.event_name == 'pull_request' || (assertion.event_name == 'push' && assertion.ref == 'refs/heads/main'))"
    ```

!!! warning "このプールに、別のリポジトリを足さない"

    次に付ける許可は、イベントの種類だけで決めています。同じプールに別のリポジトリ用のプロバイダを足すと、そのリポジトリからも同じサービスアカウントを使えてしまいます。別のリポジトリには、別のプールを作ります。

!!! note "subを条件に使う例を見たら"

    `assertion.sub` の文字列で絞る例もあります。2026年7月15日より後に作ったGitHubのリポジトリでは、`sub` に番号が入る新しい形式になり、古い例のままでは一致しません。ここでは `sub` を条件に使わないので、影響を受けません。

続いて、イベントごとに使えるサービスアカウントを決めます。

```bash
# pull_request からは plan 用だけ
gcloud iam service-accounts add-iam-policy-binding "$PLAN_SA" \
  --role=roles/iam.workloadIdentityUser \
  --member="principalSet://iam.googleapis.com/${POOL_NAME}/attribute.event_name/pull_request"

# push（入口の条件により、mainだけ）からは apply 用だけ
gcloud iam service-accounts add-iam-policy-binding "$APPLY_SA" \
  --role=roles/iam.workloadIdentityUser \
  --member="principalSet://iam.googleapis.com/${POOL_NAME}/attribute.event_name/push"
```

プルリクエストの中でワークフローを書き換え、`apply` 用のサービスアカウントを指定しても、この設定で拒否されます。

最後に、設定した条件と、GitHubに登録する値を表示します。

```bash
gcloud iam workload-identity-pools providers describe github \
  --location=global --workload-identity-pool="$POOL_ID" \
  --format='value(attributeCondition)'

echo "PROJECT_ID   = ${TF_VAR_project_id}"
echo "WIF_PROVIDER = ${POOL_NAME}/providers/github"
```

条件に、自分のリポジトリ名と番号が入っていることを確かめてください。

## ステップ5：プルリクエストを出す { #pull-request }

### GitHubに値を登録する { #variables }

リポジトリの「Settings」→「Secrets and variables」→「Actions」→「**Variables**」タブを開きます。「New repository variable」で、上で表示した2つを登録します。

| Name | Value |
| --- | --- |
| `PROJECT_ID` | 自分のプロジェクトID |
| `WIF_PROVIDER` | `projects/番号/locations/global/workloadIdentityPools/github-tf-cicd/providers/github` |

どちらもパスワードのような秘密ではないので、Secretsには入れません。

### ファイルを追加する { #files }

次の3つのファイルを、`add-bucket` という**1つのブランチ**に入れます。`main` に直接入れると、その場で `apply` が動くので注意してください。

| リポジトリでのパス | 中身 |
| --- | --- |
| `main.tf` | ステップ2のコード |
| `.terraform.lock.hcl` | `cat ~/tf-cicd/.terraform.lock.hcl` で表示した内容 |
| `.github/workflows/terraform.yml` | 下のワークフロー |

GitHubの画面だけで進められます。

1. 「Add file」→「Create new file」で `main.tf` を作り、「Commit changes」を押す
2. **Create a new branch** を選び、ブランチ名を `add-bucket` にして進む。プルリクエストの作成画面が出るが、まだ作らない
3. リポジトリの「Code」に戻り、ブランチを `add-bucket` に切り替える
4. 残りの2つを同じように作り、`add-bucket` に直接コミットする

```yaml
name: Terraform

on:
  pull_request:
    branches: [main]
  push:
    branches: [main]

# 何も書かないジョブには、リポジトリを読む権限だけを渡す
permissions:
  contents: read

env:
  TF_IN_AUTOMATION: "true"
  TF_VAR_project_id: ${{ vars.PROJECT_ID }}

jobs:
  # ---- プルリクエスト：差分を見るだけ ----
  plan:
    # フォークからのプルリクエストでは動かさない
    if: >-
      github.event_name == 'pull_request' &&
      github.event.pull_request.head.repo.full_name == github.repository
    runs-on: ubuntu-latest
    permissions:
      contents: read
      id-token: write # Google Cloudへの認証に使う身分証を受け取る
    concurrency:
      group: terraform-plan-${{ github.event.pull_request.number }}
      cancel-in-progress: true # 古いコミットのplanは止めてよい
    steps:
      - uses: actions/checkout@v7
        with:
          persist-credentials: false
      - uses: google-github-actions/auth@v3
        with:
          workload_identity_provider: ${{ vars.WIF_PROVIDER }}
          service_account: tf-cicd-plan@${{ vars.PROJECT_ID }}.iam.gserviceaccount.com
      - uses: hashicorp/setup-terraform@v4
        with:
          terraform_version: "~> 1.17"
      - run: terraform fmt -check -diff
      - run: terraform init -input=false -lockfile=readonly -backend-config="bucket=${TF_VAR_project_id}-tf-cicd-state"
      - run: terraform validate
      # 読み取り専用の権限ではロックを取れないので、-lock=false を付ける
      - run: terraform plan -input=false -lock=false

  # ---- mainへのマージ：実際に反映する ----
  apply:
    if: github.event_name == 'push' && github.ref == 'refs/heads/main'
    runs-on: ubuntu-latest
    permissions:
      contents: read
      id-token: write
    concurrency:
      group: terraform-apply
      cancel-in-progress: false # applyは途中で止めない
    steps:
      - uses: actions/checkout@v7
        with:
          persist-credentials: false
      - uses: google-github-actions/auth@v3
        with:
          workload_identity_provider: ${{ vars.WIF_PROVIDER }}
          service_account: tf-cicd-apply@${{ vars.PROJECT_ID }}.iam.gserviceaccount.com
      - uses: hashicorp/setup-terraform@v4
        with:
          terraform_version: "~> 1.17"
      - run: terraform init -input=false -lockfile=readonly -backend-config="bucket=${TF_VAR_project_id}-tf-cicd-state"
      # planをやり直し、そのplanだけを反映する。tfplanはこのジョブの外に出さない
      - run: terraform plan -input=false -lock-timeout=5m -out=tfplan
      - run: terraform apply -input=false -lock-timeout=5m tfplan
```

ワークフローの要点は次のとおりです。

| 書いてあること | 理由 |
| --- | --- |
| `id-token: write` | 身分証（OIDCトークン）を受け取るために必要。リポジトリに書き込む権限ではない |
| `-lockfile=readonly` | `.terraform.lock.hcl` を書き換えず、記録どおりのプロバイダを使う |
| `-input=false` | 入力を待って止まらないようにする |
| `concurrency` | `apply` を同時に1つだけにする。待っている実行が複数になると、新しい1つだけが残る。最新の `main` には前の変更も入っているので問題ない |
| `-lock-timeout=5m` | 手元の作業などでロックされていたら、5分まで待つ |

!!! note "アクションの版を固定する"

    `actions/checkout@v7` のようなタグは、あとから別の中身に付け替えられます。本番で使うときは、タグの代わりに**完全なコミットSHA**を書いて固定します（[GitHubの安全な使い方](https://docs.github.com/en/actions/reference/security/secure-use)）。

### planの結果を読む { #plan }

「Pull requests」→「New pull request」で、`add-bucket` から `main` へのプルリクエストを作ります。`plan` のジョブが動き始めます。`apply` は「Skipped」のままで正常です。

「Checks」タブから `plan` を開き、`terraform plan` のログを見ます。

```text
Plan: 1 to add, 0 to change, 0 to destroy.
```

作られるのが `google_storage_bucket.app` だけなら、想定どおりです。`-` や `-/+` があれば、マージしないで理由を調べます。

## ステップ6：マージしてapplyする { #merge }

`plan` の成功を確かめて、プルリクエストをマージします。「Actions」タブで、`apply` のジョブのログを開きます。`Apply complete! Resources: 1 added` と出れば成功です。

ターミナルでも確かめます。

```bash
gcloud storage buckets describe "gs://${TF_VAR_project_id}-tf-cicd" \
  --format='value(name,location)'
```

もう一度、小さな変更で流れを試しましょう。GitHubの画面で `main.tf` を開き、`location` の行の下に次を足します。コミットするときは、**新しいブランチ**を選びます。

```hcl
  labels = {
    env = "tutorial"
  }
```

プルリクエストの `plan` に `1 to change` と出たら、マージします。これからは、手元で `apply` せず、必ずプルリクエストから変更します。

## マージ前のplanと、applyの中身は違うことがある { #plan-differs }

プルリクエストで見た `plan` は、そのときの予想です。マージまでに別の変更が `main` に入ったり、誰かが手で設定を変えたりすると、差分が変わります。

今回の `apply` ジョブは、最新の状態で `plan` をやり直し、保存した `tfplan` だけを反映します。`plan` と `apply` の間に状態ファイルが変わると、`Saved plan is stale` というエラーで止まります。ただし、**やり直した差分を、反映の前に人が見る機会はありません**。次の方法で補います。

| 方法 | 内容 |
| --- | --- |
| 1つずつマージする | ほかのマージが先に入ったら、「Update branch」で `main` を取り込み、`plan` を見直してからマージする |
| 反映後のログも見る | `apply` ジョブの `plan` が、確認した差分と同じかを確かめる |
| 消す権限を渡さない | 今回のカスタムロールのように、危険な操作を権限で止める |
| 反映前に承認する | `plan` と `apply` のジョブを分け、間に人の承認を入れる |

承認には、GitHubの**Environments**にある「Required reviewers」を使えます。ただし、GitHub Free・Pro・Teamでは**公開リポジトリだけ**の機能です。非公開リポジトリではGitHub Enterpriseが必要なので、今回の構成には入れていません。

承認の対象を、反映するものと同じにするには、`tfplan` を次のジョブに渡す必要があります。`tfplan` には秘密が入ることがあるので、次の節も読んでください。

!!! warning "古いapplyを「Re-run」しない"

    過去の実行を「Re-run」すると、そのときの**古いコード**で `apply` します。新しい変更が打ち消されるおそれがあります。やり直したいときも、最新の実行かどうかを確かめてください。

## 安全に使うための注意 { #security }

### ログとplanファイルに秘密を出さない { #secrets }

`sensitive = true` を付けた値は、`plan` の画面では隠れます。しかし、**保存したplanファイルには読める形で入ります**。変数の値や状態の中身も含まれます。

- リポジトリを読める人は、GitHub Actionsのログも読める。`sensitive` を付け忘れた値や、付けていないリソース名・設定は、そのまま表示される
- `terraform show -json` や `terraform output -json`、`-raw` は、`sensitive` の値も表示する。ログに出さない
- `tfplan` を、GitHubの**アーティファクト**（実行後に残すファイル）にしない。この構成でも、ジョブの中で使い捨てている
- 認証のアクションは、作業フォルダに `gha-creds-*.json` を作る。フォルダごと保存しない
- パスワードなどは、できるだけTerraformに渡さない

### planも「安全な読み取り」とは限らない { #plan-risk }

`plan` は、プルリクエストに書かれたコードを実行します。悪意のあるコードなら、`plan` 用の権限で読めるものを外に送れます。**状態ファイルの中身も読まれる**と考えてください。`plan` 用にも強い権限を付けず、リポジトリに書き込める人を絞ります。

### フォークとpull_request_target { #forks }

**フォーク**は、リポジトリの複製です。公開リポジトリでは、誰でもフォークからプルリクエストを出せます。

| 設定・イベント | 注意 |
| --- | --- |
| フォークからの `pull_request` | 通常、GitHubは書き込み用のトークンや秘密の値を渡さない。`id-token: write` も使えず、認証は失敗する。ワークフローの `if` でもジョブを止めているが、これは無駄な失敗を減らすためのもの。フォーク側で書き換えられるので、守りにはならない |
| 非公開リポジトリの「Send write tokens to workflows from pull requests」 | フォークにも強い権限を渡す設定。**オンにしない** |
| `pull_request_target` | フォークからでも、**元のリポジトリの権限**で動く。ここで提案されたコードを取り出して `plan` すると、他人のコードを自分の権限で実行することになる。**使わない** |

「フォークでも `plan` を動かしたい」という理由で、`pull_request_target` に変えないでください。外部の人のコードは、内容を確かめてから、自分のブランチに入れ直して `plan` します。

### mainに直接入れない { #protect-main }

`main` に書き込める人は、プルリクエストなしでも `apply` を動かせます。GitHubの**ルールセット**を使うと、「プルリクエストと `plan` の成功が必要」と決められます。GitHub Freeでは公開リポジトリだけの機能で、非公開リポジトリではPro以上のプランが必要です。使えない間は、書き込める人を自分だけにしておきます。

`if` で飛ばされたジョブは、成功と同じ扱いになります。公開リポジトリでは、フォークからのプルリクエストが `plan` なしで条件を満たすことがあるので、マージする前に必ず中身を見てください。

## 片付ける { #cleanup }

GitHubの「Actions」タブで、動いている実行がないことを確かめます。Cloud Shellを開き直した場合は、[ステップ2](#prepare)の最初のブロックを先に実行してください。

### 1. GitHubからの入口を閉じる { #delete-pool }

先に入口を消すと、片付けの途中で `apply` が動くことを防げます。

```bash
gcloud iam workload-identity-pools delete "${POOL_ID:?POOL_IDが空です}" --location=global
```

### 2. Terraformで作ったものを消す { #destroy }

CI/CDにはバケットを消す権限がないので、自分のアカウントで実行します。

```bash
cd ~/tf-cicd
terraform destroy
```

消えるのが `google_storage_bucket.app` の1つだけであることを確かめて、`yes` と答えます。**`Destroy complete!` と出るまで、次に進まないでください。**

### 3. ロールとサービスアカウントを消す { #delete-iam }

プロジェクトに付けたロールを外してから、サービスアカウントとカスタムロールを消します。サービスアカウントに付けた、GitHubからの利用の許可も一緒に消えます。

```bash
gcloud projects remove-iam-policy-binding "${TF_VAR_project_id:?プロジェクトIDが空です}" \
  --member="serviceAccount:${PLAN_SA:?}" --role=roles/storage.bucketViewer \
  --condition=None
gcloud projects remove-iam-policy-binding "${TF_VAR_project_id:?プロジェクトIDが空です}" \
  --member="serviceAccount:${APPLY_SA:?}" \
  --role="projects/${TF_VAR_project_id}/roles/${ROLE_ID:?}" \
  --condition=None

gcloud iam service-accounts delete "${PLAN_SA:?}"
gcloud iam service-accounts delete "${APPLY_SA:?}"
gcloud iam roles delete "${ROLE_ID:?}" --project="${TF_VAR_project_id:?}"
```

### 4. 状態ファイル用のバケットを消す { #delete-state }

```bash
echo "gs://${STATE_BUCKET}"
```

!!! danger "名前を確かめるまで、先に進まない"

    `gs://自分のプロジェクトID-tf-cicd-state` と出ることを確かめます。ほかの名前なら、[ステップ2](#prepare)の最初のブロックからやり直します。次のコマンドは、バケットを中身ごと消します。

```bash
gcloud storage rm --recursive "gs://${STATE_BUCKET:?STATE_BUCKETが空です}"
```

バケットに付けたロールも、一緒に消えます。なお、消したバケットと中身は、初期設定では7日間、復元できる形で残ります。今回の大きさなら、料金はほぼかかりません。

### 5. GitHubのリポジトリを消す { #delete-repo }

`terraform-cicd` の「Settings」→「General」→「Danger Zone」→「Delete this repository」で消します。**リポジトリの名前をよく確かめてください。**

最後に、残っていないことを確かめ、作業用のフォルダを消します。

```bash
gcloud storage ls                              # tf-cicd の付くバケットがなければよい
gcloud iam service-accounts list               # tf-cicd-plan と tf-cicd-apply がなければよい
gcloud iam workload-identity-pools list --location=global
rm -rf ~/tf-cicd
```

!!! note "もう一度試すときは、名前を変える"

    プールは、消してから**30日間**は復元でき、その間は同じ名前で作れません。カスタムロールも、同じIDを使えるまで最長で44日かかります。すぐにやり直すなら、ステップ2の `POOL_ID` を `github-tf-cicd2`、`ROLE_ID` を `tfCicdBucketEditor2` のように変えます。GitHubの `WIF_PROVIDER` も、新しい値で登録します。

## よくあるつまずき { #troubleshooting }

設定を直した直後は、反映に5分以上かかることがあります。まず少し待ってから、「Re-run jobs」で最新の実行をやり直してください。

| 症状 | よくある原因 | 対処 |
| --- | --- | --- |
| `Failed to generate Google Cloud federated token` | 入口の条件に合っていない。または `WIF_PROVIDER` が違う | リポジトリ名の大文字・小文字と `GITHUB_OWNER_ID` を確かめ、違っていたら[条件を直す](#provider)。`WIF_PROVIDER` は、プロジェクトIDではなく**番号**で始まり、`/providers/github` で終わる |
| `init` で `iam.serviceAccounts.getAccessToken` の権限がないと出る | サービスアカウントを使う許可がない | ステップ4の `add-iam-policy-binding` を2つとも実行したか確かめる |
| `plan` の `init` で `Error 403` | `STATE_BUCKET` へのロールがない。または空の状態ファイルがまだない | ステップ2の `init` と、ステップ3のロールを確かめる |
| `init` でロックファイルのエラーが出る | `.terraform.lock.hcl` がない、または古い。Linux用の記録がない | ステップ2の[手元のPCの手順](#prepare)で作り直し、ブランチに入れる |
| `fmt -check` で失敗する | 書式が標準の形ではない | 手元で `terraform fmt` を実行し、直したファイルを入れる |
| `Error acquiring the state lock` | 手元などで別の `terraform` が動いている。または前の `apply` が途中で切れた | 終わるのを待つ。誰も実行していないと確かめられたときだけ、[ロックを外す](state.md#troubleshooting) |
| `apply` で `storage.buckets.delete` の権限がないと出る | バケットを消す、または作り直す変更をマージした | 消すつもりがなければ、コードを戻すプルリクエストを出す |
| `Error 409` でプールやカスタムロールを作れない | 以前に消した同じ名前が、まだ残っている | [名前を変える](#delete-repo) |
| `plan` も `apply` も動かない | ファイルの場所が違う、または既定のブランチが `main` ではない | `.github/workflows/terraform.yml` にあるか、ブランチ名が `main` かを確かめる |

完成したファイルは、このサイトのリポジトリの[examples/cicd](https://github.com/atinfinity/terraform-intro/tree/main/examples/cicd)にあります。Google CloudのCI/CDサービスを使う例は、Google Cloud入門の[Cloud BuildでCI/CD](https://atinfinity.github.io/google-cloud-intro/tutorial-cicd/)にあります。

あわせて、[モジュール](modules.md)、[環境の分け方](environments.md)、[既存リソースの取り込みと名前変更](refactoring.md)も読んでみてください。
