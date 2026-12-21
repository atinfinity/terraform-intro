# 参考リンク

## Terraform（HashiCorp公式） { #terraform }

- [Terraformのドキュメント](https://developer.hashicorp.com/terraform/docs)：全体の入口
- [インストール](https://developer.hashicorp.com/terraform/install)：OSごとの手順
- [Terraform言語](https://developer.hashicorp.com/terraform/language)：HCLの書き方
- [templatefile関数](https://developer.hashicorp.com/terraform/language/functions/templatefile)
- [terraform graph](https://developer.hashicorp.com/terraform/cli/commands/graph)
- [変数](https://developer.hashicorp.com/terraform/language/values/variables)：値の渡し方と優先順位
- [terraform init](https://developer.hashicorp.com/terraform/cli/commands/init)：バックエンドの移行など
- [gcsバックエンド](https://developer.hashicorp.com/terraform/language/backend/gcs)：状態ファイルをCloud Storageに置く設定
- [モジュール](https://developer.hashicorp.com/terraform/language/modules)：考え方と使い方
- [モジュールの作り方](https://developer.hashicorp.com/terraform/language/modules/develop)
- [バージョンの指定](https://developer.hashicorp.com/terraform/language/expressions/version-constraints)：`~>` などの書き方
- [workspace](https://developer.hashicorp.com/terraform/cli/workspaces)：使う場面と、向いていない場面
- [スタイルガイド](https://developer.hashicorp.com/terraform/language/style)：ファイルや環境の分け方
- [importブロック](https://developer.hashicorp.com/terraform/language/block/import)と[設定の自動生成](https://developer.hashicorp.com/terraform/language/import/generating-configuration)
- [movedブロック](https://developer.hashicorp.com/terraform/language/block/moved)
- [removedブロック](https://developer.hashicorp.com/terraform/language/block/removed)
- [lifecycle](https://developer.hashicorp.com/terraform/language/meta-arguments/lifecycle)
- [ライセンスのFAQ](https://www.hashicorp.com/en/license-faq)

## Google Cloudプロバイダ { #provider }

- [プロバイダのドキュメント](https://registry.terraform.io/providers/hashicorp/google/latest/docs)：リソースごとの引数と例
- [google_storage_bucket](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/storage_bucket)
- [google_storage_bucket_object](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/storage_bucket_object)
- [google_compute_instance](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/compute_instance)
- [google_compute_network](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/compute_network)

## Google Cloud公式 { #google-cloud }

- [Google CloudのTerraformドキュメント](https://docs.cloud.google.com/docs/terraform)
- [Cloud Storageに状態を保存する](https://docs.cloud.google.com/docs/terraform/resource-management/store-state)
- [再利用できるモジュールのベストプラクティス](https://docs.cloud.google.com/docs/terraform/best-practices/reusable-modules)
- [ルートモジュールのベストプラクティス](https://docs.cloud.google.com/docs/terraform/best-practices/root-modules)：環境ごとのフォルダの分け方
- [Cloud Storageの料金](https://cloud.google.com/storage/pricing)

## 姉妹サイト { #sister }

- [Google Cloud入門](https://atinfinity.github.io/google-cloud-intro/)：Google Cloudの全体像、料金、各サービスの解説
- [Google Cloud入門のTerraformチュートリアル](https://atinfinity.github.io/google-cloud-intro/tutorial-terraform/)：VMとファイアウォールルールをTerraformで作る
