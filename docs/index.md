# Terraform入門

このサイトを読み終えると、Terraformの基本の流れがわかり、Google Cloudのリソースをコードから作って、変えて、片付けられるようになります。想定読者は「コードは書けるけれど、Terraformは初めて」の開発者です。

題材には**Google Cloud**を使います。プロジェクトや料金の仕組みなど、Google Cloudそのものの説明は、姉妹サイトの[Google Cloud入門](https://atinfinity.github.io/google-cloud-intro/)にまとめています。

## 読む順番

1. **[Terraformとは](overview.md)**：何のためのツールか、どんな流れで使うかを図でつかむ
2. **[課金なしで試す](tutorial-local.md)**：クラウドを使わず、手元にファイルを作って流れを一周する
3. **[インストールと準備](setup.md)**：Terraformを使えるようにし、練習用のプロジェクトを用意する
4. **[最初のバケットを作る](tutorial-first-bucket.md)**：作成・変更・片付けまでを、手を動かして一周する
5. **[HCLの基本](hcl.md)**：変数やくり返しなど、コードの書き方を知る
6. **[式と関数をterraform consoleで試す](expressions.md)**：式を1行ずつ打って、結果を確かめる
7. **[同じものを複数作る](for-each.md)**：`count` と `for_each` の違いを、途中の1つを消して比べる
8. **[エラーメッセージの読み方](errors.md)**：わざと間違えて、どこを読めば直せるかを練習する
9. **[状態ファイル](state.md)**：Terraformが覚えている記録の役割と、安全な置き場所を知る
10. **[VPCとVMを作る](tutorial-vpc-vm.md)**：複数のリソースをつなげて作り、依存関係を知る
11. **[モジュール](modules.md)**：コードを部品にまとめて、使い回す
12. **[環境の分け方](environments.md)**：開発用と本番用を、混ざらないように分ける
13. **[importブロックを課金なしで試す](import-local.md)**：すでにある値を管理に入れる流れを、クラウドを使わずに練習する
14. **[既存リソースの取り込みと名前変更](refactoring.md)**：手で作ったものを管理に入れ、作り直さずに名前を変える
15. **[terraform testでコードを確かめる](testing.md)**：クラウドに接続せず、自分で決めたルールが守られているかを確かめる
16. **[静的チェック：TFLintとTrivy](static-check.md)**：間違いや危ない設定を、反映する前に見つける
17. **[CI/CDでplanとapply](tutorial-cicd.md)**：プルリクエストで差分を確かめ、マージしたら自動で反映する

知らない言葉が出てきたら[用語集](glossary.md)を、公式ドキュメントを読みたいときは[参考リンク](references.md)を見てください。

## 料金について

Terraform本体は無料で使えます。料金がかかるのは、Terraformで作ったGoogle Cloudのリソースです。このサイトのチュートリアルは、できるだけ無料枠に収まる小さな構成にしています。[VPCとVMを作る](tutorial-vpc-vm.md)では、外部IPアドレスに少額の料金がかかります。次の7ページは、クラウドに何も作らないので料金がかかりません。課金の設定をしなくても試せます：[課金なしで試す](tutorial-local.md)、[式と関数](expressions.md)、[同じものを複数作る](for-each.md)、[エラーメッセージの読み方](errors.md)、[importブロックを課金なしで試す](import-local.md)、[terraform test](testing.md)、[静的チェック](static-check.md)。どのチュートリアルも、終わったら必ず片付けてください。

!!! note "情報の時点"

    このサイトは、2026年12月時点の情報（Terraform 1.17、Google Cloudプロバイダ 8.x）をもとにしています。料金や無料枠の条件は変わることがあるので、操作の前に[公式の料金ページ](https://cloud.google.com/storage/pricing)も確認してください。
