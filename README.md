# Terraform入門

Terraformを初めて使う開発者向けに、Google Cloudを題材にして、基本の流れ・HCLの書き方・状態ファイルの扱いをまとめたサイトです。[Zensical](https://zensical.org/)で管理し、GitHub Pagesで公開しています。

公開URL: https://atinfinity.github.io/terraform-intro/

Google Cloudそのものの入門は、姉妹サイトの[Google Cloud入門](https://atinfinity.github.io/google-cloud-intro/)にまとめています。

## ローカルでプレビュー

```bash
pip install zensical
zensical serve
```

ブラウザで http://localhost:8000 を開くと、編集内容がその場で反映されます。

## 構成

- `docs/` … ページのMarkdownと画像
- `diagrams/` … 図のSVGソース（PNGの作り方は下記）
- `examples/` … チュートリアルで使うTerraformのコード
- `zensical.toml` … サイト設定とナビゲーション
- `.github/workflows/docs.yml` … `main` へのpushでGitHub Pagesへ自動デプロイ
- `.github/workflows/docs-check.yml` … PRでサイトのビルドを確認
- `.github/workflows/examples-check.yml` … PRで `examples/` の書式・文法・テストを確認（Google Cloudには接続しない）

`examples/` には `.terraform.lock.hcl` を入れていません。指定した範囲で最新のプロバイダでも文法に問題がないことを、CIで確かめるためです。自分の構成では、Gitに入れてください。

## 図の作り方

`docs/images/` の図（PNG）は、`diagrams/` にあるSVGから作ります。SVGを編集したら、同じ名前でPNGを書き出します。

```bash
rsvg-convert diagrams/x.svg -o docs/images/x.png
```

`rsvg-convert` はlibrsvgに含まれています（macOSなら `brew install librsvg`）。文字は「Hiragino Sans」（コードはMenlo）で描いているので、ほかの環境では字形や幅が変わることがあります。
