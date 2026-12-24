# 実機受け入れ確認（配布版）— MuseScore Studio 4.7.8 / Windows

`tools/build_dist.js` が生成する単一 QML（配布版）を、Windows 実機の MuseScore Studio 4.7.8 で実行した記録である。Issue #13 フェーズ3 の確定確認にあたる。

- 実施日: 2026-12-20 00:00〜00:13（JST）
- 実施: エージェント（Spark）が `de device` で対象の PC を遠隔操作して代行した。操作は人間の指示による
- 使用した配布物: `MovableDoSolfege_v4.8.1.zip`（SHA-256 `0a728caad49023778a8bb28ad2ff288f324a0b5dde5d87add3baab817306f45c`）
- 配置したファイル: `Plugins/MovableDoSolfege/MovableDoSolfege.qml`（展開後の SHA-256 `3d088cd991060ca11e7365efdd608c272ddb938f329c1d1ec08d0050a814ff9b`）
- 検証スコア: `test/fixtures/check_score.musicxml` を `.mscz` に変換したもの（2 段・8 小節、調号 なし → ♯1 → ♭1）
- 証跡: スクリーンショット 6 枚（下表の「証跡」列）

環境:

| 項目 | 値 |
|---|---|
| OS | Windows 10.0.26300 |
| MuseScore | MuseScore Studio 4.7.8（`C:\Program Files\MuseScore 4\bin\MuseScore4.exe`） |
| プラグインフォルダ | `C:\Users\<ユーザー名>\OneDrive\ドキュメント\MuseScore4\Plugins`（Documents は OneDrive へリダイレクトしている） |

## 結果

| # | 確認内容 | 判定 | 確認できたこと | 証跡 |
|---|---|---|---|---|
| 1 | プラグインの一覧と版 | OK | プラグインの管理に `MovableDoSolfege` が「バージョン: 4.8.1」で表示され、有効化できた。メニューにも `MovableDoSolfege` が出た | `01-plugin-manager-version.png`, `02-plugin-enabled.png` |
| 2 | ダイアログが開く | OK | 設定項目がすべて表示され、欠けも空欄もなかった。既定は、配色が「ダーク（固定）」、位置が「譜表の下」、和音が「全構成音」である | `03-dialog.png` |
| 3 | 付与 | OK | 3 区間を検出した（二長調 88% / ヘ長調 53% / イ短調 86%）。46 個の階名と調名 3 件を書き込んだ。譜面では、転調 2 回、タイ後半の省略、和音の縦積み（mi/re/do/ti）、2 段すべてへの付与を目視で確かめた | `04-apply.png` |
| 4 | 削除（既定: 階名らしいテキストだけ） | OK | `テキスト候補 101 件 / 一致 89 件 / 除外 12 件` と表示された（除外は調名 `D-Dur / 二長調` など）。保存後の `.mscz` を解析し、階名 0 件と調名 3 件の残存を確認した。v4.8 で報告された「削除が効かない」不具合は再現しなかった | `05-delete.png` |
| 5 | Undo | OK | 編集メニューに「『移動ド階名: 付与』を元に戻す」が出た。実行すると付与が 1 回で戻り、タブの未保存マークも消えた | `06-undo-menu.png` |
| 6 | 表示（フォント・文字化け） | OK | 階名も調名も文字化けせず、サイズも崩れなかった。調名は五線の上部に 11 pt で表示された | `03-dialog.png`, `04-apply.png` |

保存したスコアの裏付け:

| 段階 | `<text>` 要素 | 階名 | 調名 |
|---|---|---|---|
| 付与後 | 49 | 46 | 3 |
| 削除後 | 3 | 0 | 3 |

## 実施中に分かったこと

- プラグインの重複: 作業開始時、Plugins の中に配布版のフォルダが 2 つ（`MovableDoSolfege_v4.8.1/MovableDoSolfege/` と `_backup_split/MovableDoSolfege/`）あり、プラグインの管理にも `MovableDoSolfege` が 2 つ表示された。`Documents/MuseScore4/_plugins_backup_2026-12-19/` へ退避し、`Plugins/MovableDoSolfege/` の 1 つだけに整理した。
- zip の解凍先: zip の中身が `MovableDoSolfege/` フォルダであるため、「新しいフォルダに解凍」すると `Plugins/MovableDoSolfege_v4.8.1/MovableDoSolfege/` と 1 階層深くなる。Plugins の直下へ解凍するのが正しい。
- ダイアログの初回クリック: ダイアログを開いた直後の最初のクリックは、ウィンドウのアクティブ化に使われることがある。その場合ボタンは反応しない。自動操作上の注意で、手動操作では意識しなくてよい。
- 既知の制限（削除 → 付与 → Undo の 2 回目で調名だけ残る）は、今回の手順では再確認していない。Linux 4.7.8 の記録（`docs/acceptance-4.7.8-linux.md`）を参照する。

## 残り

- フェーズ3 の合否はこれで確定した。Issue #13 のチェックリストを更新する。
- スコアは削除後の状態で保存済みで、未保存の変更はない。
