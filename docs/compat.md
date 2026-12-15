# MuseScore 実機 API 互換性記録 (#1)

`tools/probe_api.qml`（v1.1 以降）の実行結果を、環境ごとにこのファイルへ記録します。

## 記録の手順

1. `test/4-test-harness` ブランチで probe を実行する（手順は各 PR 本文を参照）
2. ダイアログに表示されたテキストをコピーする（実行直後に全選択済み。Ctrl+C でコピー。または出力されたログ `MovableDoSolfege_probe.log` の中身を使う）
3. 転記したセクションをこのファイルに追記してコミットし、`test/4-test-harness` へ push する:

   ```bash
   git add docs/compat.md
   git commit -m "docs(#1): probe 実行結果を記録"
   git push origin test/4-test-harness
   ```

4. リポジトリへの書き込み権限がない場合は、push の代わりに PR コメントへログの内容を貼り付けても構いません。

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
