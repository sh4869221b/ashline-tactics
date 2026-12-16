# ASHLINE ｜ 灰潮線

水没した産業都市。夜明けまでに、最後の一隻を水門の向こうへ送り届ける。

**ASHLINE（灰潮線）** は Linux x86_64 向けの一人用 3D ターン制戦術ゲームです。沿岸復旧局の 8 人から 4 人を選び、浸水した 6 地区で警備機と対峙します。ゲームの言語は日本語です。オフラインで遊べます。

## 試遊版の起動

[GitHub Releases](https://github.com/sh4869221b/ashline-tactics/releases/tag/v0.1.0) の Assets から Linux 用の `.tar.gz` と同名の `.sha256` を同じフォルダーに保存します。ターミナルでそのフォルダーを開きます。

```bash
sha256sum -c ASHLINE-0.1.0-linux-x86_64.tar.gz.sha256
tar -xzf ASHLINE-0.1.0-linux-x86_64.tar.gz
./ASHLINE/ASHLINE
```

Wayland セッションではランチャーが Wayland を指定します。XWayland を使う場合は `./ASHLINE/ASHLINE --display-driver x11` と指定してください。ビルド中の変更は main ブランチにあり、試遊版に含まれる仕様は [v0.1.0 の説明](https://github.com/sh4869221b/ashline-tactics/tree/v0.1.0) で確認できます。

## 遊び方

タイトルから「新しい作戦」→ 難易度 →「任務に出撃」。各隊員は 2 AP で開始します。移動先や敵機を左クリックして予測を確認し、同じ場所をもう一度クリックするか Enter で確定します。右クリックで取り消せます。

| 操作 | 機能 |
|---|---|
| 1 ～ 4、Tab | 隊員を選択、次に行動できる隊員へ |
| M、F、B | 移動、パルス、破砕球 |
| R、O、V | 固有能力、監視、防御 |
| C、Space | 端末の接続・記録筒の回収、ターン終了 |
| WASD、中ドラッグ、Q / E、ホイール | 視点移動、回転、拡縮 |
| X、G、L、Home | 壁を低く表示、移動範囲、行動記録、全景 |
| F3 | 観察モード。ドラッグで回転、ホイールで拡縮、1 ～ 4 で隊員を表示、R / F で高さ調整。F3 か Esc で元の視点へ |
| Esc、F1、F11 | 取消・中断、遊び方、全画面 |

攻撃を受ける方向に資材箱や壁が隣接していれば、半遮蔽で命中 −22、全遮蔽で −40。連続した壁は射線も遮ります。高所は命中 ＋10。破砕球は選んだ中心を含む 3 × 3 マスの壁と障害物を瓦礫に変えます。崩れた部分は通り抜けられ、遮蔽を失います。味方への影響も予測欄で確認できます。移動先を選ぶと敵が現在位置から狙える方向に点と盾が表示されます。赤い点は露出、半分の盾は半遮蔽、全面の盾は全遮蔽。経路の ! は監視に反応される地点です。

| 職種 | 固有能力 | 育成の例 |
|---|---|---|
| 先導士 | スリップで AP を使わず機動 | 距離延長か、露出した相手への威力強化 |
| 隔壁士 | 防護ドームで周辺の味方を保護 | 反応強化か、障壁の広域化 |
| 修復士 | 再接続で耐久を回復 | 周辺への連鎖か、遠隔修復 |
| 解体士 | 共鳴タグで標識を付け、破砕球を 2 個携行 | 携行数追加か、味方への影響を除外 |

任務成功で出撃班と控えの全員が経験を獲得。70、170、310 XP 到達後、作戦卓で隊員を選び、昇進ごとに二つの能力から一つを習得します。負傷した隊員は次の 1 任務だけ耐久が 2 下がります。全 6 任務を終えると、育成済みの班で各任務を再び選べます。

保存は行動と編成の確定後に自動で行われます。通常は `~/.local/share/ashline-tactics/`、XDG_DATA_HOME を指定した環境ではその配下です。保存本体は `campaign.json`、一つ前の正常な記録は `campaign.bak` です。新しい作戦を開始すると既存の進行を置き換えます。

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

## 動作試験

[Linux build and playtest](https://github.com/sh4869221b/ashline-tactics/actions/workflows/linux.yml) は新規チェックアウトから書き出し、実際のランチャー経由でプレイし、全任務の進行と [公開試遊版のセーブ互換性](tools/fixtures/v0.1.0/README.md) を検査します。検査では通常のセーブを使用しません。

ビルド後は配布ファイルを展開し、X11（Xvfb）と Wayland（Weston）で画面を描画して操作を確認します。Wayland 検査専用の別マシンには Ubuntu の OS パッケージから仮想デスクトップの Weston を入れます。Weston はゲームのビルド・同梱・通常起動には不要です。GPU とデスクトップ環境に依存する挙動は実機でご確認ください。

## ライセンス

[MIT](LICENSE)。エンジンとフォントの出所および同梱する許諾表示は [THIRD_PARTY.md](THIRD_PARTY.md) に記載しています。
