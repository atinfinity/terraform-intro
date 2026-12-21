# チュートリアル：VPCとVMを作る

VPCネットワーク・サブネット・ファイアウォールルール・VMの4つを、1つの構成で作ります。リソースどうしの**依存関係**と、起動スクリプト（VMの起動時に自動で実行されるスクリプト）に値を渡す方法を学びます。所要時間は30〜40分程度です。

<figure markdown="span">
  ![ブラウザからのHTTPが、VPCネットワークtf-netのファイアウォールルールtf-allow-httpを通り、サブネットtf-subnetの中のVM tf-webに届く構成図](images/vpc-vm.png){ .diagram }
  <figcaption>ブラウザからVMのWebページを見られるようにする</figcaption>
</figure>

| 作るもの | 名前 | 役割 |
| --- | --- | --- |
| VPCネットワーク | `tf-net` | Google Cloudの中に作る、自分専用のネットワーク |
| サブネット | `tf-subnet` | ネットワークの中の、IPアドレスの範囲（`10.0.1.0/24`） |
| ファイアウォールルール | `tf-allow-http` | HTTP（80番ポート）の通信だけを通す |
| VM | `tf-web` | nginxでWebページを表示する。ゾーン（リージョンの中の区画）は `us-central1-a`、大きさはe2-micro |

!!! warning "少額の料金がかかります"

    e2-microのVMと標準永続ディスクは、us-central1なら無料枠の対象です（VMは1台を1か月動かす分まで）。ただし、**外部IPアドレス**（インターネットから届くIPアドレス）は無料枠の一覧に含まれず、VMで使っている間は1時間あたり0.005ドルです（[ネットワークの料金](https://cloud.google.com/vpc/network-pricing)）。数時間なら数円ですが、消し忘れると1か月で500円を超えることがあります。終わったら必ず[片付け](#cleanup)まで進めてください。

[インストールと準備](setup.md)がまだなら、先に済ませてください。[最初のバケットを作る](tutorial-first-bucket.md)と[HCLの基本](hcl.md)を読んでおくと、スムーズです。

## ステップ1：準備する { #prepare }

Compute EngineのAPIを有効にします。

```bash
# PROJECT_ID は自分のプロジェクトIDに置き換える
gcloud config set project PROJECT_ID
export TF_VAR_project_id=$(gcloud config get project)
echo "$TF_VAR_project_id"   # 自分のプロジェクトIDが出ることを確かめる

gcloud services enable compute.googleapis.com
```

今回はファイルが6つあるので、このサイトのリポジトリからコピーします。

```bash
git clone https://github.com/atinfinity/terraform-intro.git ~/terraform-intro
mkdir -p ~/tf-vm
cp -r ~/terraform-intro/examples/vpc-vm/. ~/tf-vm/
cd ~/tf-vm && ls
```

| ファイル | 書いてあるもの |
| --- | --- |
| `versions.tf` | Terraformとプロバイダのバージョン、操作するプロジェクト |
| `variables.tf` | 変数（プロジェクトID、リージョン、ページに表示する文） |
| `network.tf` | ネットワーク、サブネット、ファイアウォールルール |
| `vm.tf` | VM |
| `outputs.tf` | 作ったあとに表示するURL |
| `setup.sh.tftpl` | 起動スクリプトのひな形 |

## ステップ2：コードを読む { #code }

### ネットワーク（network.tf） { #network }

```hcl
# VPCネットワーク。サブネットは自動で作らず、下で自分で作る
resource "google_compute_network" "main" {
  name                    = "tf-net"
  auto_create_subnetworks = false
}

# サブネット。上のネットワークの中に作る
resource "google_compute_subnetwork" "main" {
  name          = "tf-subnet"
  region        = var.region
  network       = google_compute_network.main.id
  ip_cidr_range = "10.0.1.0/24"
}

# HTTP（80番ポート）だけを、tf-web タグの付いたVMに通す
resource "google_compute_firewall" "http" {
  name          = "tf-allow-http"
  network       = google_compute_network.main.id
  direction     = "INGRESS"
  source_ranges = ["0.0.0.0/0"]
  target_tags   = ["tf-web"]

  allow {
    protocol = "tcp"
    ports    = ["80"]
  }
}
```

サブネットとファイアウォールルールの `network` は、どちらも `google_compute_network.main.id` を**参照**しています。「このネットワークの中に作る」という意味です。

ファイアウォールルールの `source_ranges = ["0.0.0.0/0"]` は「どこからでも」を表します。公開するWebページなので、こうしています。新しく作ったVPCネットワークは、外から入る通信を初めはすべて止め、外へ出る通信は通します。SSH（22番ポート）を通すルールは作らないので、このVMにはSSHで入れません。

### VM（vm.tf） { #vm }

```hcl
resource "google_compute_instance" "web" {
  name         = "tf-web"
  machine_type = "e2-micro"
  zone         = "${var.region}-a"
  tags         = ["tf-web"]

  boot_disk {
    initialize_params {
      image = "debian-cloud/debian-12"
      size  = 10
      type  = "pd-standard"
    }
  }

  network_interface {
    subnetwork = google_compute_subnetwork.main.id
    access_config {} # 空のブロックで、外部IPを付ける
  }

  # テンプレートの ${message} に値を埋め込んで、起動スクリプトにする
  metadata_startup_script = templatefile("${path.module}/setup.sh.tftpl", {
    message = var.message
  })
}
```

`subnetwork` でサブネットを参照しています。`tags` の `tf-web` は、ファイアウォールルールの `target_tags` と同じ文字にします。ルールは、このタグが付いたVMだけに適用されます。

### 起動スクリプトのひな形（setup.sh.tftpl） { #templatefile }

```bash
#!/bin/bash
# nginxが入っていなければ入れる
if ! command -v nginx > /dev/null 2>&1; then
  apt-get -o DPkg::Lock::Timeout=120 update
  apt-get -o DPkg::Lock::Timeout=120 install -y nginx
fi

# トップページを書く
cat > /var/www/html/index.html <<'HTML'
<!DOCTYPE html>
<meta charset="utf-8">
<h1>${message}</h1>
HTML
```

`${message}` の部分に、Terraformが値を埋め込みます。`templatefile(ファイル, { 名前 = 値 })` は、ひな形に値を埋め込んだ文字列を返す関数です。ここでは変数 `message` の値が入ります。

!!! note "シェルの変数と見分ける"

    ひな形の中の `${ }` は、すべてTerraformが値を埋め込む場所とみなされます。シェルの変数を使いたいときは、`$NAME` と書くか、`$${NAME}` のように `$` を重ねます。

    また、起動スクリプトの中身は、VMの設定にも[状態ファイル](state.md)にもそのまま残ります。パスワードなどの秘密の値は埋め込まないでください。

## ステップ3：依存関係を見る { #dependency }

このコードには、作る順番をどこにも書いていません。Terraformは参照をたどって、順番を自分で決めます。

<figure markdown="span">
  ![ネットワークtf-netを最初に作り、次にサブネットtf-subnetとファイアウォールルールtf-allow-httpを同時に作り、最後にサブネットを参照するVM tf-webを作る。destroyのときは逆の順番で消す](images/dependency.png){ .diagram }
  <figcaption>参照される側を先に作る。互いに関係のないものは、同時に作れる</figcaption>
</figure>

`terraform graph` で、Terraformが読み取った依存関係を表示できます。

```bash
terraform init
terraform graph
```

```text
  "google_compute_firewall.http" -> "google_compute_network.main";
  "google_compute_instance.web" -> "google_compute_subnetwork.main";
  "google_compute_subnetwork.main" -> "google_compute_network.main";
```

これは出力の一部です。矢印は「左が右を必要とする」という意味で、上の図の矢印とは向きが逆です。出力はDOTという図の書式なので、[Graphviz](https://graphviz.org/)を入れれば `terraform graph | dot -Tsvg > graph.svg` で図にできます。

!!! tip "depends_onは、参照で表せないときだけ使う"

    参照がないのに順番を守りたいときは、`depends_on = [リソース]` と書いて依存関係を足せます。ただ、必要以上に書くと、同時に作れるものまで待つようになります。まず参照で書けないかを考えましょう。

    VMとファイアウォールルールは、タグの文字が同じだけで、参照はしていません。そのため、どちらが先にできるかは決まっていません。両方そろえばページが見えるので、今回はこれで問題ありません。

## ステップ4：作って確かめる { #apply }

```bash
terraform plan
```

`Plan: 4 to add, 0 to change, 0 to destroy.` と出ることを確かめて、作ります。

```bash
terraform apply
```

`yes` と入力すると、ネットワークから順に `Creating...` と `Creation complete` が表示されます。最後に出る `url` が、WebページのURLです。

起動スクリプトがnginxを入れるのに、1〜2分かかります。少し待ってから確かめます。

```bash
curl "$(terraform output -raw url)"
```

`<h1>Hello, Terraform!</h1>` を含むHTMLが出れば成功です。ブラウザで見るときは、`http://` のまま開きます。

## ステップ5：値を変えて、作り直しを見る { #replace }

ページに表示する文を変えてみます。

```bash
export TF_VAR_message="Hello from a new VM"
terraform plan
```

VMに `-/+` が付き、`metadata_startup_script` に `# forces replacement` と出ます。まとめは次のとおりです。

```text
Plan: 1 to add, 0 to change, 1 to destroy.
```

起動スクリプトを `metadata_startup_script` で渡すと、中身が変わったときに**VMが作り直されます**。新しいVMで、新しいスクリプトが最初から動くようにするためです。ネットワークなどの、変わっていないものはそのまま残ります。

作り直すと、VMのディスクの中身は消え、外部IPアドレスも変わることがあります。今回は消えて困るものがないので、そのまま反映します。

```bash
terraform apply
```

1〜2分待ってから、もう一度 `curl "$(terraform output -raw url)"` を実行すると、新しい文が表示されます。

!!! warning "消えて困るデータは、VMの外に置く"

    作り直しが起きても困らないように、データはCloud Storageやデータベースなど、VMとは別の場所に置くのが基本です。

## ステップ6：片付ける { #cleanup }

Cloud Shellを開き直した場合は、先に[プロジェクトの設定](setup.md#gcloud)をやり直してください。

```bash
cd ~/tf-vm
export TF_VAR_project_id=$(gcloud config get project)
echo "$TF_VAR_project_id"   # 自分のプロジェクトIDが出ることを確かめる
```

```bash
terraform destroy
```

4つのリソースが `-` 付きで表示されます。確かめて `yes` と入力すると、作ったときと逆の順番で消えます。

```text
Destroy complete! Resources: 4 destroyed.
```

料金がかかるVMと、ネットワークが残っていないことを確かめます。

```bash
gcloud compute instances list   # tf-web がなければよい
gcloud compute networks list    # tf-net がなければよい
```

!!! danger "destroyの前にフォルダを消さない"

    `~/tf-vm` には状態ファイルが入っています。先に消すと `terraform destroy` で片付けられなくなり、外部IPなどの料金がかかり続けます。その場合は、次の順番で手で消します。`zone` を変えていたら、`--zone` も同じ値にします。ゾーンは `gcloud compute instances list` で確かめられます。

    ```bash
    gcloud compute instances delete tf-web --zone=us-central1-a
    gcloud compute firewall-rules delete tf-allow-http
    gcloud compute networks subnets delete tf-subnet --region=us-central1
    gcloud compute networks delete tf-net
    ```

## よくあるつまずき { #troubleshooting }

| 症状 | よくある原因 | 対処 |
| --- | --- | --- |
| `git clone` で `already exists` と出る | 前にコピーしたフォルダがある | `git -C ~/terraform-intro pull` で新しくしてから、`cp` に進む |
| `var.project_id` の入力を求められる | Cloud Shellを開き直して、変数が消えた | [プロジェクトの設定](setup.md#gcloud)をやり直し、`cd ~/tf-vm` と `export TF_VAR_project_id=$(gcloud config get project)` を実行する。ステップ5まで進んでいたら、`TF_VAR_message` も設定し直す |
| `Compute Engine API has not been used` と出る | APIが有効になっていない | ステップ1の `gcloud services enable` を実行し、数分待ってからやり直す |
| `already exists`（`Error 409`）で作れない | 同じ名前のリソースがすでにある | 前回の片付け漏れなら、上の手で消す手順を行う |
| `ZONE_RESOURCE_POOL_EXHAUSTED` と出る | そのゾーンの空きが足りない | 時間をおくか、`vm.tf` の `zone` の `-a` を `-b` に変えて `apply` し直す |
| `curl` がつながらない（作った直後） | 起動スクリプトが動いている途中 | 1〜2分待ってから、もう一度試す |
| `curl` がつながらない（待っても） | `tags` と `target_tags` がずれている、または起動スクリプトが失敗した | 両方が `tf-web` か確かめる。スクリプトのログは `gcloud compute instances get-serial-port-output tf-web --zone=us-central1-a` で見る |
| `destroy` でネットワークが `already being used by` と出て消せない | 手で作ったVMやルールが、`tf-net` の中に残っている | 先にそれを消してから、`terraform destroy` をやり直す |
| ひな形で `vars map does not contain key` と出る | シェルの変数を `${NAME}` と書いている | `$NAME` か `$${NAME}` に直す |

これで、複数のリソースがつながった構成を作れるようになりました。コードの書き方を見直すなら[HCLの基本](hcl.md)、記録のしくみを知るなら[状態ファイル](state.md)に戻ってみてください。
