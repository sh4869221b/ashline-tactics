# ASHLINE ｜ 灰潮線

水没した産業都市を舞台にした、オリジナルの 3D ターン制戦術ゲームです。

現在はビルドと描画確認の準備段階です。プレイ可能な版は後続のリリースで案内します。

## クリーンビルド

Linux x86_64、Bash、Python 3.10 以降の標準ライブラリ、curl、GNU tar、gzip、coreutils と通常の Linux デスクトップ実行ライブラリを使用します。

```bash
git clone https://github.com/sh4869221b/ashline-tactics.git
cd ashline-tactics
bash tools/build.sh
cd dist
sha256sum -c ASHLINE-linux-x86_64.tar.gz.sha256
tar -xzf ASHLINE-linux-x86_64.tar.gz
./ASHLINE/ASHLINE
```

初回のみ [Godot 4.7.2 の公式 GitHub リリース](https://github.com/godotengine/godot/releases/tag/4.7.2-stable) から約 1.36 GB の検証済みエディタとテンプレートのアーカイブを取得します。以降は `ASHLINE_OFFLINE=1 bash tools/build.sh` で通信なしでビルドできます。ゲーム自体の実行にはネット接続も Godot のインストールも不要です。

## ライセンス

[MIT](LICENSE)。エンジンとフォントの出所および同梱する許諾表示は [THIRD_PARTY.md](THIRD_PARTY.md) に記載しています。
