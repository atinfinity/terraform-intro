# インストールと準備

!!! tip "課金の設定がまだなら"

    Terraformを入れるだけで、課金もGoogle Cloudの準備もなしに流れを一周できる[チュートリアル](tutorial-local.md)があります。その場合は、このページの[2. Terraformを入れる](#install)だけで足ります。

Terraformを動かす場所は、**Cloud Shell**と**手元のPC**のどちらでもかまいません。初めてなら、認証の準備がいらないCloud Shellがおすすめです。

| | Cloud Shell | 手元のPC |
| --- | --- | --- |
| 使うもの | ブラウザだけ | Terraformとgcloud CLI |
| Google Cloudの認証 | 準備はいらない | `gcloud auth application-default login` を実行する |
| 向いている場面 | まず試したいとき | 普段のエディタやGitで続けたいとき |

## 1. 練習用のプロジェクトを用意する { #project }

課金を有効にした、練習用のプロジェクトを1つ用意します。本番で使っているプロジェクトは避けてください。作り方と予算アラートの設定は、Google Cloud入門の[Compute Engineのチュートリアル](https://atinfinity.github.io/google-cloud-intro/tutorial/)の最初の手順と同じです。

## 2. Terraformを入れる { #install }

=== "Cloud Shell"

    [Cloud Shell](https://shell.cloud.google.com/)を開き、Terraformが入っているか確かめます。

    ```bash
    terraform version
    ```

    `Terraform v1.x.x` と出れば、そのまま使えます。`command not found` と出たら、ホームディレクトリに入れます。Cloud Shellでは、ホームディレクトリの中身だけが次回も残ります。

    ```bash
    # 新しい版は https://releases.hashicorp.com/terraform/ で確認する
    TF_VERSION=1.17.3
    TF_URL="https://releases.hashicorp.com/terraform/${TF_VERSION}"
    mkdir -p ~/bin && cd /tmp
    curl -fsSLO "${TF_URL}/terraform_${TF_VERSION}_linux_amd64.zip"
    curl -fsSLO "${TF_URL}/terraform_${TF_VERSION}_SHA256SUMS"

    # 正しくダウンロードできたか確かめてから展開する（OK と出ればよい）
    sha256sum --ignore-missing -c "terraform_${TF_VERSION}_SHA256SUMS" && \
      unzip -o "terraform_${TF_VERSION}_linux_amd64.zip" terraform -d ~/bin

    cd ~
    export PATH="$HOME/bin:$PATH"
    terraform version
    ```

    Cloud Shellを開き直して `command not found` に戻ったら、`export PATH="$HOME/bin:$PATH"` をもう一度実行します。

=== "macOS"

    [Homebrew](https://brew.sh/)で入れます。

    ```bash
    brew tap hashicorp/tap
    brew install hashicorp/tap/terraform
    terraform version
    ```

=== "Linux・Windows"

    [公式のインストール手順](https://developer.hashicorp.com/terraform/install)に従います。Linuxにはパッケージマネージャー用のリポジトリが、Windowsには実行ファイルのZIPが用意されています。入れたら `terraform version` で確かめます。

## 3. gcloudを設定する { #gcloud }

操作するプロジェクトを設定し、Cloud StorageのAPIを有効にします。手元のPCにgcloud CLIがない場合は、先に[インストール](https://atinfinity.github.io/google-cloud-intro/gcloud-basics/#install)してください。

```bash
# PROJECT_ID は自分のプロジェクトIDに置き換える
gcloud config set project PROJECT_ID

# Cloud StorageのAPIを有効にする（すでに有効なら何も変わらない）
gcloud services enable storage.googleapis.com
```

Cloud Shellで承認を求める画面が出たら、「承認」を押します。

!!! warning "Cloud Shellを開き直したら、設定し直す"

    Cloud Shellでは、`gcloud config set` の設定や `export` した変数は、そのタブだけのものです。開き直したら、続きを始める前に次を実行してください。

    ```bash
    # PROJECT_ID は自分のプロジェクトIDに置き換える
    gcloud config set project PROJECT_ID
    export TF_VAR_project_id=$(gcloud config get project)
    echo "$TF_VAR_project_id"   # 自分のプロジェクトIDが出ればよい

    # Terraformを自分でホームディレクトリに入れた場合だけ
    export PATH="$HOME/bin:$PATH"
    ```

    `TF_VAR_project_id` は、次のチュートリアルで使う変数です。

## 4. 手元のPCなら、認証する { #auth }

Cloud Shellでは、この手順はいりません。手元のPCでは、Terraformが使う認証情報を作ります。

```bash
gcloud auth application-default login
```

ブラウザが開くので、プロジェクトを使えるアカウントでログインします。`gcloud auth login` は `gcloud` コマンド用の認証なので、それだけではTerraformから使えません。

!!! danger "サービスアカウントキーを作らない"

    「サービスアカウントのJSONキーを作り、コードから読み込む」という手順を見かけることがあります。キーは漏れると悪用されやすいので、このサイトでは使いません。上のログインで十分です。

準備ができたら、[最初のバケットを作る](tutorial-first-bucket.md)に進みましょう。
