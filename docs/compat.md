# MuseScore 実機 API 互換性記録（#1）

`tools/probe_api.qml`（v1.1 以降）の実行結果を、環境ごとにこのファイルへ記録する。probe とは、実機で MuseScore の API の動作を確かめるプラグインである（手順は [`tools/README.md`](../tools/README.md)）。

## 記録の手順

1. probe を実行するブランチを決め、そのブランチで probe を動かす（手順は各 Pull Request の本文を参照）。
2. ダイアログのスクリーンショットを撮る。4.7.8 ではコピーもログ出力も機能しないため、添付で記録する。
3. 転記したセクションをこのファイルに追記してコミットし、同じブランチへ push する。

   ```bash
   git add docs/compat.md
   git commit -m "docs(#1): probe 実行結果を記録"
   git push origin <ブランチ名>
   ```

4. リポジトリへの書き込み権限がない場合は、push の代わりに Pull Request のコメントへスクリーンショットを添付してもよい。

記録は日付の古い順に並べる。

## 記録テンプレート

ここからコピーして使う。

### 環境
- 記録日: YYYY-MM-DD（ログ「実行日時:」の値）
- OS: （ログ「OS:」の行の値）
- MuseScore バージョン: （ログ「MuseScore.version:」の値。拡張機能のコンテキストでは `undefined` になるため、`Qt.application.version` の値も書く）
- MuseScore apiVersion: （ログ「MuseScore.apiVersion:」の値）
- Qt バージョン: （ログ「Qt.application.version:」の値）
- 検証スコア: （ログ「スコア名:」の値）

### 結果

`MovableDoSolfege_probe.log` の `OK / FAIL / WARN / SKIP` の行を、そのまま貼り付ける。ログを出力できない環境（4.7.8）では、ダイアログの表示を貼り付ける。

```
（ここに貼り付け）
```

### 判定

- [ ] 全項目 `OK` → Pull Request をマージしてよい
- [ ] `FAIL` あり → マージを中断する。該当の API と検討中の回避策を Pull Request のコメントへ書く

## 記録済みの実行結果

### 2026-12-15 / Windows / probe v1.3 以前（読み込み失敗）

環境:

- 記録日: 2026-12-15（MuseScore 本体ログより）
- OS: Windows（`Gui platform: "windows"`）
- MuseScore バージョン: MuseScore Studio 4.7.8, build: 261202124
- プラグインの配置先: `C:/Users/<ユーザー名>/OneDrive/ドキュメント/MuseScore4/Plugins/tools/probe_api.qml`

結果（再現を防ぐため残す）:

```
ERROR | ExtensionBuilder::load | Failed to load QML file: .../tools/probe_api.qml
ERROR | ExtensionBuilder::load | ".../tools/probe_api.qml:25 FileIO is not a type"
```

MuseScore Studio 4.7.8 のプラグイン API には `FileIO` 型が存在しない。`FileIO` を使うプローブ（v1.1〜v1.3）は QML の読み込み自体が失敗し、ダイアログが空になる。ログ出力もコンソール出力も行われない。

そのため、v1.4 以降は `FileIO` に依存しない。`FileIO` が使える環境では、probe は QML と同じフォルダへログを出力する。使えない環境では、ダイアログに表示したテキストを手元に残す。4.7.8 ではコピーもできないことが、のちの記録で分かっている。

### 2026-12-15 / Windows / probe v1.5（初回成功）

環境:

- 記録日: 2026-12-15（実行日時 2026-12-15T13:16:39Z）
- OS: Windows（`OS: windows`）
- MuseScore バージョン: MuseScore Studio 4.7.8, build 261202124（`Qt.application.version = 4.7.8` より）
- 検証スコア: Score（未保存の新規スコア）
- FileIO: 利用不可（4.7.8 の制約どおり。ダイアログからのコピーで取得）

結果（全項目 OK）:

```
OK   Cursor.keySignature = 2
OK   note.tpc = 20
OK   note.tpc2 = 20
OK   note.placement = 1
OK   Cursor.add(STAFF_TEXT)
OK   removeElement(STAFF_TEXT)
OK   rewind(SELECTION_START): segment あり
```

判定:

- [x] 全項目 `OK`。probe は合格で、その結果を Pull Request のマージ判断に使える
- `MuseScore.version` と `MuseScore.apiVersion` は、拡張機能のコンテキストでは `undefined` になる。バージョンは `Qt.application.version` から取得する必要がある
- 補足: 今回は未保存の新規スコアで確認した。#1 の受け入れテストを完了するときは、複数段・転調・タイ入りの固定確認用スコアでも再実行する

### 2026-12-15 / Windows / probe v1.6（記録方法の確認）

v1.6 を実行したが、MuseScore 本体ログ（`MuseScore_*.log`）に `MDS-PROBE` の行は記録されなかった。あわせて、次の制約が分かった。

- 4.7.8 の拡張機能のコンテキストでは、QML の `console.log` は本体ログへ流れない
- `FileIO` 型が存在しない（前述の記録のとおり）
- 拡張機能のダイアログからは、クリップボードへコピーできない

MuseScore Studio 4.7.8 では、結果をプログラムから書き出す経路がすべて使えない。この環境で結果を残す方法は、ダイアログのスクリーンショットの添付（または表示内容の手動転記）を基本とする。`MDS-PROBE` の目印を付けた console 出力は、`console.log` がログへ流れる環境（旧バージョンなど）でのみ機能する。

結果の取得方法にかかわらず、v1.5 の実行で主要な API 7 項目がすべて `OK` であることは確認済みである（上の記録を参照）。残っていたのは記録方法の整備だけだった。

### 2026-12-20 / Linux / probe v1.6（固定スコア）

`test/fixtures/check_score.musicxml`（2 段・8 小節、調号 なし → ♯1 → ♭1）を開いた状態で probe v1.6 を実行した。未保存の新規スコアでの確認（2026-12-15）に対する、固定スコアでの再実行にあたる。

- 実行: 2026-12-20T01:57:50Z（ダイアログの「実行日時」より）
- 環境: Linux / MuseScore Studio 4.7.8（`Qt.application.version = 4.7.8`）
- 結果の取得: ダイアログの表示を転記した（4.7.8 では FileIO、console.log、クリップボードが使えないため）
- 合計: OK 6 / FAIL 0 / WARN・SKIP 1

```
=== MDS-PROBE START (#1) ===
実行日時: 2026-12-20T01:57:50.887Z
OS: linux
Qt.application.version: 4.7.8
スコア名: Score
スコアの保存: 一時ファイル（MuseScore ログから取得）
FileIO: 利用不可（MuseScore ログから取得）
OK   Cursor.keySignature = 2
OK   note.tpc = 18
OK   note.tpc2 = 18
OK   note.placement = 1
OK   Cursor.add(STAFF_TEXT)
OK   removeElement(STAFF_TEXT)
WARN rewind(SELECTION_START): segment なし（非選択の可能性）
=== MDS-PROBE END ===
```

判定:

- 主要な 6 項目は固定スコアでも `OK`。調号は先頭小節の ♯2 を読めている（`Cursor.keySignature = 2`）
- `rewind(SELECTION_START)` の `WARN` は、実行時に対象の範囲を選択していなかったためである。probe は選択がないと `segment` を返さない。選択ありでの `OK` は 2026-12-15 の記録（Windows / v1.5）で確認済みで、API の不具合ではない
- 結果をファイルへ書き出せなかったため、probe の画面に「ファイルへは出力できませんでした」と表示されることも確認した（v1.6 のフォールバック表示）

### 2026-12-20 / Windows / 統合版（配布版）の初回実機検証

配布版の単一 QML（`MovableDoSolfege_v4.8.1.zip`、`MovableDoSolfege.qml` 1 ファイル）を、MuseScore Studio 4.7.8（Windows）に置いて実行した記録である。

- 設置: `Plugins/MovableDoSolfege/MovableDoSolfege.qml`（1 ファイル）
- 結果: 一覧に「バージョン: 4.8.1」で表示され、有効化できた。ダイアログの表示、付与（3 区間 D-Dur 88% / F-Dur 53% / a-Moll 86%、46 階名と調名 3 件）、削除（`候補 101 / 一致 89 / 除外 12`、保存後の `.mscz` で階名 0 件）、Undo（`『移動ド階名: 付与』を元に戻す`）のいずれも成功し、表示の崩れもなかった
- 詳細とスクリーンショットの対応: [acceptance-4.7.8-windows.md](acceptance-4.7.8-windows.md)
- 注意: 設置直後に「削除が効かない」不具合（v4.8）が出た。原因は `lib/textmatch.js` の引数不足で、v4.8.1 で修正済みである。配布版では委譲のラッパーを削除するため、`set` を省略した呼び出しが例外になっていた

## 制約の出典

次に挙げる制約は、4.x 共通の既知の問題である。

- 拡張機能のダイアログにフォーカスがある間、`cmd()` など API 経由のアクションが黙って失敗する。MuseScore 本体の UI コンテキスト解決の不具合で、プラグインのウィンドウにフォーカスがあると `currentUiContext()` が `UiCtxUnknown` になる。`UiCtxNotationOpened` を要求するアクションは「no one can handle the action」として破棄される。dialog 型のプラグイン向けには修正の試み（commit `48aa4949d8`、Pull Request #24887）があるが、form 型の拡張（apiversion=2）では MS 4.7 でも未修正と報告されている → [MuseScore issue #24673](https://github.com/musescore/MuseScore/issues/24673)
- プラグイン API には専用のクリップボード機能がない（入出力とも）。不可視の `TextEdit` 要素を使う回避策がフォーラムで報告されているが、この環境の拡張機能ダイアログでは実測でコピーできなかった → [musescore.org フォーラム #329615](https://musescore.org/en/node/329615)
- `console.log` が Windows の本体ログにも端末にも出力されない（4.x 全般。Linux の端末では出る。3.x の Plugin Creator にあった出力ペーンは 4.x で廃止された）→ [MuseScore issue #34266](https://github.com/musescore/MuseScore/issues/34266)
- Qt 本来の `TextEdit` はクリップボードに対応している（`cut()/copy()/paste()`）。Ctrl+C が効かない原因は、MuseScore 側のフォーカス解決にある → [Qt 6 TextEdit ドキュメント](https://doc.qt.io/qt-6/qml-qtquick-textedit.html)

スクリーンショットによる記録は暫定の対処ではない。MuseScore 側の問題（#24673 / #34266）が解決するまでの間、この環境での正規の記録方法である。
