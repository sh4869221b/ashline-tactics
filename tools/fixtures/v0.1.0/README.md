# ASHLINE v0.1.0 からの継続試験

[公開した Linux 版](https://github.com/sh4869221b/ashline-tactics/releases/tag/v0.1.0) のゲーム本体に組み込んだ操作試験で生成した自動保存です。全てテスト専用の一時プロファイルを使い、生成後の JSON は編集していません。ユーザーの保存データは含まれません。

| ファイル | 保存した場面 |
| --- | --- |
| reserves.json | 控えの隊員 4 を先頭に編成した直後 |
| promoted.json | 第 3 任務を終え、出撃した 4 名がそれぞれ異なる 2 段階の能力を取得 |
| deployed.json | 第 4 任務で移動能力と破砕球を使用した直後 |
| cleared.json | 第 6 任務を終え、全任務の完了を記録 |

`tools/build.sh` は 4 件の原本の SHA-256 を検査します。各自動保存のコピーを対象に、配布用ランチャーを 2 回起動します。それぞれタイトル画面から再開し、自動保存とバックアップの更新を検査します。元の編成・全員の経験値や取得能力・現場の破壊・次の任務を含む全フィールドを比較します。通常のセーブ領域を使いません。

配布版を展開して単独で試験する場合はリポジトリのルートで実行します。

```bash
python3 tools/verify_upgrade.py ./ASHLINE/ASHLINE
```

過去の公開ファイルを使って原本を再採取する場合のみ、以下のコマンドを実行します。配布ゲームのビルドはリポジトリに含まれる原本を使い、旧バージョンのダウンロードを必要としません。

```bash
python3 tools/collect_preview.py ASHLINE-0.1.0-linux-x86_64.tar.gz out/v010-copy
sha256sum tools/fixtures/v0.1.0/*.json out/v010-copy/*.json
```
