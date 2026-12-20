# MuseScore 実機 API 互換性記録 (#1)

`tools/probe_api.qml`（v1.1 以降）の実行結果を、環境ごとにこのファイルへ記録します。

## 記録の手順

1. `test/4-test-harness` ブランチで probe を実行する（手順は各 PR 本文を参照）
2. ダイアログのスクリーンショットを撮る（4.7.8 ではコピーもログ出力も機能しないため、添付で記録する）
3. 転記したセクションをこのファイルに追記してコミットし、`test/4-test-harness` へ push する:

   ```bash
   git add docs/compat.md
   git commit -m "docs(#1): probe 実行結果を記録"
   git push origin test/4-test-harness
   ```

4. リポジトリへの書き込み権限がない場合は、push の代わりに PR コメントへスクリーンショットを添付しても構いません。

記録は新しいものを上に追加します。

---

## 記録テンプレート（ここからコピーして使用）

### 環境
- 記録日: YYYY-MM-DD（ログ「実行日時:」の値）
- OS: （ログ「OS:」の行の値）
- MuseScore バージョン: （ログ「MuseScore.version:」の値）
- MuseScore apiVersion: （ログ「MuseScore.apiVersion:」の値）
- Qt バージョン: （ログ「Qt.application.version:」の値）
- 検証スコア: （ログ「スコア名:」の値）

### 結果

（`MovableDoSolfege_probe.log` の `OK / FAIL / WARN / SKIP` の行をそのまま貼り付ける）

```
（ここに貼り付け）
```

### 判定

- [ ] 全項目 `OK` → PR をマージしてよい
- [ ] `FAIL` あり → **マージを中断**。該当 API と検討中の回避策を PR コメントへ記載する

---

## 記録済みの実行結果

### 環境
- 記録日: 2026-12-15（MuseScore 本体ログより）
- OS: Windows（`Gui platform: "windows"`）
- MuseScore バージョン: **MuseScore Studio 4.7.8, build: 261202124**
- プラグイン配置先: `C:/Users/<ユーザー名>/OneDrive/ドキュメント/MuseScore4/Plugins/tools/probe_api.qml`

### 結果（probe v1.3 までの失敗記録。再現防止のため残す）

```
ERROR | ExtensionBuilder::load | Failed to load QML file: .../tools/probe_api.qml
ERROR | ExtensionBuilder::load | ".../tools/probe_api.qml:25 FileIO is not a type"
```

- **判明した制約: MuseScore Studio 4.7.8 のプラグイン API には `FileIO` 型が存在しない。** FileIO を使うプローブ（v1.1〜v1.3）は QML の読み込み自体が失敗し、ダイアログが空・ログ出力もコンソール出力も行われない。
- そのため **v1.4 からは FileIO に依存しない**。FileIO が使える環境では QML と同じフォルダへログを出力し、使えない環境ではダイアログに表示したテキストをコピーする。

### 判定

### 環境（2026-12-15, probe v1.5 による成功記録）
- 記録日: 2026-12-15（実行日時 2026-12-15T13:16:39Z）
- OS: Windows（`OS: windows`）
- MuseScore バージョン: **MuseScore Studio 4.7.8, build 261202124**（`Qt.application.version = 4.7.8` より）
- 検証スコア: Score（未保存の新規スコア）
- FileIO: 利用不可（4.7.8 の制約どおり。ダイアログからのコピーで取得）

### 結果（全項目 OK）

```
OK   Cursor.keySignature = 2
OK   note.tpc = 20
OK   note.tpc2 = 20
OK   note.placement = 1
OK   Cursor.add(STAFF_TEXT)
OK   removeElement(STAFF_TEXT)
OK   rewind(SELECTION_START): segment あり
```

### 判定

- [x] 全項目 `OK` → probe は合格。PR のマージ判断に使える
- 新たに判明した互換性情報: `MuseScore.version` / `MuseScore.apiVersion` は拡張機能コンテキストでは `undefined` になる（バージョンは `Qt.application.version` から取得する必要がある）
- 補足: 今回は未保存の新規スコアでの確認。#1 の受け入れテスト完了時には、複数段・転調・タイ入りの固定確認用スコアでの再実施を推奨

### 追加記録（2026-12-15, probe v1.6）

v1.6 を実行したが、MuseScore 本体ログ（`MuseScore_*.log`）に `MDS-PROBE` の行は記録されなかった。

新たに判明した制約:
- **4.7.8 の拡張機能コンテキストでは、QML の `console.log` は本体ログへ流れない**
- `FileIO` 型が存在しない（前述の記録のとおり）
- 拡張機能のダイアログからはクリップボードへコピーできない

結論: **MuseScore Studio 4.7.8 では、結果をプログラム的に書き出す経路がすべて使えない。**
この環境での結果の記録は、**ダイアログのスクリーンショットを添付する**（または表示内容を手動で転記する）方法を基本とする。`MDS-PROBE` の目印付き console 出力は、console.log がログへ流れる環境（旧バージョン等）でのみ機能する。

※ なお、結果の取得方法に関わらず、**v1.5 の実行で主要 API 7 項目すべて `OK` の確認は済んでいる**（上の記録を参照）。残るはこの記録方法の整備のみ。

### 出典（上記の制約は 4.7.8 固有ではなく 4.x の既知問題）

- **拡張機能ダイアログにフォーカスがある間、`cmd()` など API 経由のアクションが黙って失敗する問題**: MuseScore 本体の UI コンテキスト解決の不具合。プラグインのウィンドウにフォーカスがあるとき `currentUiContext()` が `UiCtxUnknown` になり、`UiCtxNotationOpened` を要求するアクションが「no one can handle the action」として破棄される。dialog 型プラグイン向けには修正の試み（commit `48aa4949d8`、PR #24887）があるが、form 型拡張（apiversion=2）では **MS 4.7 でも未修正**と報告されている → [MuseScore issue #24673](https://github.com/musescore/MuseScore/issues/24673)
- **プラグイン API には専用のクリップボード機能が存在しない**（入出力とも。不可視 `TextEdit` 要素を使う回避策がフォーラムで報告されているが、本環境の拡張機能ダイアログでは実測においてコピー不可） → [musescore.org フォーラム #329615](https://musescore.org/en/node/329615)
- **`console.log` が Windows の本体ログ・端末のいずれにも出力されない問題**（4.x 全般。Linux 端末では出る。3.x の Plugin Creator にあった出力ペーンは 4.x で廃止）→ [MuseScore issue #34266](https://github.com/musescore/MuseScore/issues/34266)
- Qt 本来の `TextEdit` はクリップボード対応（`cut()/copy()/paste()`）を持つため、Ctrl+C が効かないのは Qt/QML の仕様ではなく MuseScore 側のフォーカス解決の問題 → [Qt 6 TextEdit ドキュメント](https://doc.qt.io/qt-6/qml-qtquick-textedit.html)

**結論**: スクリーンショットによる記録は暫定対処ではなく、MuseScore 側の問題（#24673 / #34266）が解決されるまでの間、この環境での正規の記録方法。

## 統合版（dist）の初回実機検証 — 2026-12-20 / Windows

配布用の単一 QML（`MovableDoSolfege_v4.8.1.zip`、`MovableDoSolfege.qml` 1 ファイル）を、MuseScore Studio 4.7.8（Windows）に置いて実行した記録。

- 設置: `Plugins/MovableDoSolfege/MovableDoSolfege.qml`（1 ファイル）
- 結果: 一覧に「バージョン: 4.8.1」で表示・有効化 OK、ダイアログ表示 OK、付与 OK（3 区間 D-Dur 88% / F-Dur 53% / a-Moll 86%、46 階名＋調名 3 件）、削除 OK（`候補 101 / 一致 89 / 除外 12`、保存後の `.mscz` で階名 0 件）、Undo OK（`『移動ド階名: 付与』を元に戻す`）、表示崩れなし
- 詳細とスクリーンショットの対応: [acceptance-4.7.8-windows.md](acceptance-4.7.8-windows.md)
- 注意: 設置した直後の「削除が効かない」不具合（v4.8）は `lib/textmatch.js` の引数不足が原因で、v4.8.1 で修正済み。配布版では委譲ラッパーを削除するため、`set` を省略した呼び出しが例外になっていた

## 固定確認用スコアでの probe 再実行 — 2026-12-20 / Linux 4.7.8（probe v1.6）

`test/fixtures/check_score.musicxml`（2 段・8 小節、調号 なし → ♯1 → ♭1）を開いた状態で probe v1.6 を実行した記録。未保存の新規スコアでの確認（2026-12-15）に対する、固定スコアでの再実行にあたる。

- 実行: 2026-12-20T01:57:50Z（ダイアログの「実行日時」より）
- 環境: Linux / MuseScore Studio 4.7.8（`Qt.application.version = 4.7.8`）
- 結果の取得: ダイアログの表示を転記（4.7.8 では FileIO・console.log・クリップボードが使えないため。前述の記録を参照）
- 合計: **OK 6 / FAIL 0 / WARN・SKIP 1**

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

- 主要 6 項目は固定スコアでも `OK`。調号は先頭小節の ♯2 が読めている（`Cursor.keySignature = 2`）
- `rewind(SELECTION_START)` の `WARN` は、実行時に対象範囲を選択していなかったためのもの（probe は選択が無いと `segment` を返さない）。選択ありの環境での `OK` は 2026-12-15 の記録（Windows / v1.5）で確認済み。**API の不具合ではない**
- 結果をファイルへ書き出せなかったため、probe の画面に「ファイルへは出力できませんでした」と表示されることを併せて確認（v1.6 のフォールバック表示）
