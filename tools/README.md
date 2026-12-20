# tools — 開発用スクリプト

| ファイル | 用途 |
|---|---|
| `build_dist.js` | 配布用の単一 QML（`dist/`）を生成する（#13 フェーズ1） |
| `verify_dist.js` | dist の機械検証。同じ回帰テストと分割版との等価性を確認する（#13 フェーズ2） |
| `probe_api.qml` | MuseScore 実機での API 動作確認プローブ（配布物には含めない） |

## 配布用単一ファイルのビルド

```bash
node --test                 # 回帰テスト（textmatch / build_dist）
node tools/build_dist.js    # dist/MovableDoSolfege.qml, zip, SHA256SUMS を生成
node tools/verify_dist.js   # dist の検証（テスト＋等価性＋静的性質）
```

- 生成物 `dist/` はコミットしない（`.gitignore` 済み）。Release には zip と `SHA256SUMS` を添付する
- 同じ入力から 2 回ビルドすると差分ゼロになる（zip のタイムスタンプ固定）
- **改行コードは問わない**: 入力の BOM と CRLF はビルド時に LF へ正規化する。Windows の作業コピー（`core.autocrlf=true`）でもそのまま実行できる（`tests/build_dist.test.js` で固定）
- ソースは `MovableDoSolfege.qml` と `lib/textmatch.js`。編集はこちらに対して行い、dist は再生成する

### リリース（手動・Actions を使わない場合）

GitHub Actions が使えない／止まっている環境でも、同じ検証を通したうえで手元からリリースできる。

```bash
node --test && node tools/build_dist.js && node tools/verify_dist.js
git tag v4.8.2          # MovableDoSolfege.qml の version と一致させる
git push origin v4.8.2
gh release create v4.8.2 dist/MovableDoSolfege_v4.8.2.zip dist/SHA256SUMS \
  --verify-tag --title "MovableDoSolfege v4.8.2" --notes-file release_notes.md
```

Release の本文は `.github/workflows/release.yml` の NOTES と同じ文面を使う（`release_notes.md` に書き出し、チェックサムだけ実際の値に差し替える）。タグを push しない場合は先に `git tag` で作る（`--verify-tag` があるため、`gh release create` だけでは作られない）。zip と `SHA256SUMS` の両方を添付する。

作業ツリーが別コミットのままだと、その成果物がタグに添付される。実行前に `git rev-parse HEAD` と `git rev-parse v4.8.2^{commit}` が同じことを確かめる。

---

# probe_api.qml — API 動作確認プローブ（#1）手順書

MuseScore 実機で未確認 API の動作を一括確認するテスト専用プラグインです。配布物には含めません。

## 重要: 結果の記録はスクリーンショットが基本です

**MuseScore Studio 4.7.8（Windows）では、probe の結果をプログラム的に書き出す経路がすべて使えません**（実測・詳細は `docs/compat.md` を参照）:

| 経路 | 4.7.8 での状況 |
|---|---|
| `FileIO` によるファイル出力 | ❌ `FileIO is not a type`（型が存在しない） |
| `console.log` → 本体ログ | ❌ 拡張機能コンテキストでは本体ログに流れない |
| ダイアログからのコピー | ❌ 拡張機能のダイアログではクリップボードに渡らない |

そのため、結果の取得と記録は **ダイアログのスクリーンショット** を基本としてください:

1. probe を実行すると、ダイアログに「API プローブ結果: OK n / FAIL n / WARN・SKIP n」と結果の全文が表示される
2. **ダイアログのスクリーンショットを撮る**（Windows: Win+Shift+S など）
3. スクリーンショットを PR コメントへ添付する（これが実機確認の記録になる）
4. 要点（各 API の OK/FAIL・実行日時・バージョン情報）を `docs/compat.md` のテンプレートへ手動転記する

補助として、`FileIO` を持つ環境では probe_api.qml と同じフォルダへ `MovableDoSolfege_probe.log` を出力し、`console.log` が本体ログに流れる環境では `MDS-PROBE` 目印で検索できます。いずれも 4.7.8 では使えません（結果内の「FileIO:」の行に出力可否が表示されます）。

> **この挙動は MuseScore 側の既知問題です**（probe の不具合ではありません）:
> - 拡張機能ダイアログにフォーカスがある間、`cmd()` など API 経由のアクションが黙って失敗する（`UiCtxUnknown` 問題。MS 4.7 でも未修正）→ [MuseScore #24673](https://github.com/musescore/MuseScore/issues/24673)
> - プラグイン API にはクリップボードアクセスが存在しない → [musescore.org #329615](https://musescore.org/en/node/329615)
> - `console.log` が Windows では本体ログ・端末のいずれにも出ない（4.x 全般）→ [MuseScore #34266](https://github.com/musescore/MuseScore/issues/34266)
>
> Qt 本来の `TextEdit` はコピー機能を持つため（[Qt 6 ドキュメント](https://doc.qt.io/qt-6/qml-qtquick-textedit.html)）、直る可能性はあるものの本体修正待ちです。

## 使い方

1. ブランチ `test/4-test-harness` の `tools/probe_api.qml` を取得する
2. プラグインフォルダへコピーする:
   - macOS: `cp tools/probe_api.qml ~/Documents/MuseScore4/Plugins/`
   - Windows (PowerShell): `copy tools\probe_api.qml "$env:USERPROFILE\Documents\MuseScore4\Plugins\"`
   - ※ 古いバージョンをコピーしていた場合は必ず上書きする
3. MuseScore を（再）起動する（プラグイン一覧は起動時に読み込まれるため）
4. 確認用スコアを開く
5. 初回のみ `Plugins` > `Manage Plugins` で「移動ド階名 API プローブ」を有効化
6. `Plugins` > `移動ド階名 API プローブ` を実行する

## 合格条件（ログ／ダイアログに表示される各行）

| 出力 | 合格条件 |
|---|---|
| `Cursor.keySignature` | 数値を返す |
| `note.tpc` / `note.tpc2` | 数値を返す |
| `Cursor.add(STAFF_TEXT)` | `OK` |
| `removeElement(STAFF_TEXT)` | `OK` |
| `rewind(SELECTION_START)` | 選択状態で `segment あり` |

全項目 `OK` なら PR のマージ判断に使えます。`FAIL` が出た場合はマージを中断し、該当 API と検討中の回避策を PR コメントへ記載してください。

## バージョン履歴と既知の制約

| バージョン | 変更 / 制約 |
|---|---|
| v1.1〜v1.3 | `FileIO` を静的に使用。4.7.8 では QML の読み込み自体が失敗（ダイアログが空になる） |
| v1.4 | `plugin` id 参照を使用。4.7.8 の ExtensionBuilder 経由では `ReferenceError: plugin is not defined` |
| v1.5 | id 参照を廃止し実機で成功（7 項目すべて OK）。ただしダイアログからのコピーが機能しないことが判明 |
| **v1.6（現行）** | 取得経路を整理: ダイアログ表示（目視・スクショ用）＋ FileIO 環境では同階層ログ ＋ MDS-PROBE 目印付き console 出力。4.7.8 ではスクショが唯一の確実な記録方法 |

## 関連ドキュメント

- 実行結果の記録先とテンプレート: [`docs/compat.md`](../docs/compat.md)
- 実測に基づく制約の一覧（4.7.8 / Windows）: `docs/compat.md` の「記録済みの実行結果」
