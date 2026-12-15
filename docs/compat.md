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

（まだ記録はありません。新しいものをこの下に追加します）
