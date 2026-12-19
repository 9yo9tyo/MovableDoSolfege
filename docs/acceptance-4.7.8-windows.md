# 実機受け入れ確認（配布版 dist）— MuseScore Studio 4.7.8 / Windows

`tools/build_dist.js` が生成する単一 QML（配布版）を、Windows 実機の MuseScore Studio 4.7.8 で実行した記録です。Issue #13 フェーズ3 の確定確認にあたります。

- 実施日: 2026-12-20 00:00〜00:13（JST）
- 実施: エージェント（Spark）が `de device` で NucBox_K10 を遠隔操作して代行。操作は人間の指示による
- 使用した配布物: `MovableDoSolfege_v4.8.1.zip`（SHA-256 `0a728caad49023778a8bb28ad2ff288f324a0b5dde5d87add3baab817306f45c`）
- 配置したファイル: `Plugins/MovableDoSolfege/MovableDoSolfege.qml`（展開後の SHA-256 `3d088cd991060ca11e7365efdd608c272ddb938f329c1d1ec08d0050a814ff9b`）
- 検証スコア: `test/fixtures/check_score.musicxml` を `.mscz` に変換したもの（2 段・8 小節、調号 なし → ♯1 → ♭1）
- 証跡: スクリーンショット 6 枚（下表の「証跡」列）

環境:

| 項目 | 値 |
|---|---|
| OS | Windows 10.0.26300（NucBox_K10、ユーザー 近藤誠也） |
| MuseScore | MuseScore Studio 4.7.8（`C:\Program Files\MuseScore 4\bin\MuseScore4.exe`） |
| プラグインフォルダ | `C:\Users\近藤誠也\OneDrive\ドキュメント\MuseScore4\Plugins`（Documents は OneDrive へリダイレクト） |

## 結果

| # | 確認内容 | 判定 | 確認できたこと | 証跡 |
|---|---|---|---|---|
| 1 | プラグインの一覧と版 | OK | プラグインの管理に `MovableDoSolfege` が「バージョン: 4.8.1」で表示され、有効化できた。メニューにも `MovableDoSolfege` が出る | `01-plugin-manager-version.png`, `02-plugin-enabled.png` |
| 2 | ダイアログが開く | OK | 設定項目がすべて表示され、欠け・空欄なし。配色は「ダーク（固定）」、位置は「譜表の下」、和音は「全構成音」が既定 | `03-dialog.png` |
| 3 | 付与 | OK | 3 区間を検出（二長調 88% / ヘ長調 53% / イ短調 86%）。46 個の階名と調名 3 件を書き込み。譜面で転調 2 回、タイ後半の省略、和音の縦積み（mi/re/do/ti）、2 段すべてへの付与を目視 | `04-apply.png` |
| 4 | 削除（既定: 階名らしいテキストだけ） | OK | `テキスト候補 101 件 / 一致 89 件 / 除外 12 件`（除外は調名 `D-Dur / 二長調` など）。保存後の `.mscz` を解析し、階名 0 件・調名 3 件が残存を確認。**v4.8 で報告された「削除が効かない」不具合は再現しない** | `05-delete.png` |
| 5 | Undo | OK | 編集メニューに「『移動ド階名: 付与』を元に戻す」が出て、実行すると付与が 1 回で戻る（タブの未保存マークも消える） | `06-undo-menu.png` |
| 6 | 表示（フォント・文字化け） | OK | 階名・調名とも文字化け・サイズ崩れなし。調名は五線上部に 11 pt で表示 | `03-dialog.png`, `04-apply.png` |

保存したスコアの裏付け:

| 段階 | `<text>` 要素 | 階名 | 調名 |
|---|---|---|---|
| 付与後 | 49 | 46 | 3 |
| 削除後 | 3 | 0 | 3 |

## 実施中に分かったこと

- **プラグインの重複**: 作業開始時、Plugins 内に配布版のフォルダが 2 つ（`MovableDoSolfege_v4.8.1/MovableDoSolfege/` と `_backup_split/MovableDoSolfege/`）あり、プラグインの管理に `MovableDoSolfege` が 2 つ表示された。`Documents/MuseScore4/_plugins_backup_2026-12-19/` へ退避し、`Plugins/MovableDoSolfege/` の 1 つだけに整理した
- **zip の解凍先**: zip の中身が `MovableDoSolfege/` フォルダなので、「新しいフォルダに解凍」すると `Plugins/MovableDoSolfege_v4.8.1/MovableDoSolfege/` と 1 階層深くなる。README のとおり **Plugins 直下へ解凍する**のが正しい
- **ダイアログの初回クリック**: ダイアログを開いた直後の最初のクリックはウィンドウのアクティブ化に消費され、ボタンが反応しないことがある（自動操作上の注意。手動操作では意識不要）
- 既知の制限（削除 → 付与 → Undo の 2 回目で調名だけ残る）は今回の手順では再確認していない。Linux 4.7.8 の記録（`docs/acceptance-4.7.8-linux.md`）を参照

## 残り

- フェーズ3 の合否はこれで確定。Issue #13 のチェックリストを更新する
- スコアは削除後の状態で保存済み（未保存の変更なし）
