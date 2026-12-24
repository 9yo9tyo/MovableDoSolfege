# tools — 開発用スクリプト

開発版のビルドと検証に使うスクリプトと、実機での API 確認に使うプローブを置いている。

| ファイル | 用途 |
|---|---|
| `build_dist.js` | 配布版の単一 QML（`dist/MovableDoSolfege.qml`）と zip、`SHA256SUMS` を生成する（#13 フェーズ1） |
| `verify_dist.js` | 配布版の機械検証。回帰テストと、開発版との等価性（同じ楽譜から同じ結果が出るか）を確認する（#13 フェーズ2） |
| `probe_api.qml` | 実機で MuseScore の API の動作を確かめる probe。配布版には含めない |

配布版とは、開発版（`MovableDoSolfege.qml` と `lib/`）を 1 つの QML にまとめ、MuseScore に置いて使えるようにしたものである。

## 配布版のビルド

```bash
node --test                 # 回帰テスト（textmatch / keybanner / build_dist）
node tools/build_dist.js    # dist/MovableDoSolfege.qml, zip, SHA256SUMS を生成
node tools/verify_dist.js   # 配布版の検証（テスト＋等価性＋静的性質）
```

- 生成物の `dist/` はコミットしない（`.gitignore` 済み）。Release には zip と `SHA256SUMS` を添付する。
- 同じ入力から 2 回ビルドすると、差分はゼロになる（zip のタイムスタンプは固定）。
- 改行コードは問わない。入力の BOM と CRLF はビルド時に LF へ正規化するため、Windows の作業コピー（`core.autocrlf=true`）でもそのまま実行できる（`tests/build_dist.test.js` で固定）。
- 編集は `MovableDoSolfege.qml` と `lib/textmatch.js` に対して行い、`dist/` は再生成する。
- 静的性質とは、実行せずに確かめられる条件である。配布版に開発用の設定が残っていないか、`id: plugin` の位置が正しいかなどを含む。

### リリース（手動・Actions を使わない場合）

GitHub Actions が使えない、または止まっている環境でも、同じ検証を通せば手元からリリースできる。

```bash
node --test && node tools/build_dist.js && node tools/verify_dist.js
git tag v4.8.6          # MovableDoSolfege.qml の version と一致させる
git push origin v4.8.6
gh release create v4.8.6 dist/MovableDoSolfege_v4.8.6.zip dist/SHA256SUMS \
  --verify-tag --title "MovableDoSolfege v4.8.6" --notes-file release_notes.md
```

Release の本文には、`.github/workflows/release.yml` の NOTES と同じ文面を使う。文面を `release_notes.md` に書き出し、チェックサムだけ実際の値に差し替える。タグを push しない場合は先に `git tag` で作る（`--verify-tag` があるため、`gh release create` だけではタグは作られない）。zip と `SHA256SUMS` の両方を添付する。

作業ツリーが別のコミットのままだと、その成果物がタグに添付される。実行前に `git rev-parse HEAD` と `git rev-parse v4.8.6^{commit}` が同じ値を返すことを確かめる。

## probe_api.qml による API 動作確認（#1）

`probe_api.qml` は、MuseScore の実機で未確認の API の動作を一括で確かめるプラグインである。テスト専用で、配布版には含めない。

### 結果はスクリーンショットで残す

MuseScore Studio 4.7.8（Windows）では、probe の結果をプログラムから書き出す経路がすべて使えない（実測。詳細は `docs/compat.md`）。

| 経路 | 4.7.8 での状況 |
|---|---|
| `FileIO` によるファイル出力 | 不可。`FileIO is not a type`（型が存在しない） |
| `console.log` から本体ログへ | 不可。拡張機能のコンテキストでは本体ログに流れない |
| ダイアログからのコピー | 不可。拡張機能のダイアログではクリップボードに渡らない |

そのため、結果はダイアログのスクリーンショットで残す。

1. probe を実行すると、ダイアログに「API プローブ結果: OK n / FAIL n / WARN・SKIP n」と結果の全文が表示される。
2. ダイアログのスクリーンショットを撮る（Windows なら Win+Shift+S など）。
3. スクリーンショットを Pull Request のコメントへ添付する。これが実機確認の記録になる。
4. 要点（各 API の OK と FAIL、実行日時、バージョン情報）を `docs/compat.md` のテンプレートへ手動で転記する。

補助の経路も用意してある。`FileIO` を持つ環境では probe と同じフォルダへ `MovableDoSolfege_probe.log` を出力し、`console.log` が本体ログに流れる環境では `MDS-PROBE` の目印で検索できる。どちらも 4.7.8 では使えない。出力の可否は、結果の「FileIO:」の行に出る。

これは MuseScore 側の既知の問題で、probe の不具合ではない。

- 拡張機能のダイアログにフォーカスがある間、`cmd()` など API 経由のアクションが黙って失敗する（`UiCtxUnknown` 問題。MS 4.7 でも未修正）→ [MuseScore #24673](https://github.com/musescore/MuseScore/issues/24673)
- プラグイン API にはクリップボードへのアクセスがない → [musescore.org #329615](https://musescore.org/en/node/329615)
- `console.log` が Windows では本体ログにも端末にも出ない（4.x 全般）→ [MuseScore #34266](https://github.com/musescore/MuseScore/issues/34266)

Qt 本来の `TextEdit` はコピー機能を持つため（[Qt 6 ドキュメント](https://doc.qt.io/qt-6/qml-qtquick-textedit.html)）、直る余地はある。現状は本体の修正を待つ。

### 使い方

1. リポジトリの `tools/probe_api.qml` を取得する。
2. プラグインフォルダへコピーする。
   - macOS: `cp tools/probe_api.qml ~/Documents/MuseScore4/Plugins/`
   - Windows (PowerShell): `copy tools\probe_api.qml "$env:USERPROFILE\Documents\MuseScore4\Plugins\"`
   - 古いバージョンをコピーしていた場合は、必ず上書きする。
3. MuseScore を起動し直す。プラグインの一覧は起動時に読み込まれる。
4. 確認用のスコアを開く。
5. 初回だけ、プラグイン → プラグインの管理 で「移動ド階名 API プローブ」を有効にする。
6. プラグイン → 移動ド階名 API プローブ を実行する。

### 合格条件

ダイアログとログに、次の行が表示される。

| 出力 | 合格条件 |
|---|---|
| `Cursor.keySignature` | 数値を返す |
| `note.tpc` / `note.tpc2` | 数値を返す |
| `Cursor.add(STAFF_TEXT)` | `OK` |
| `removeElement(STAFF_TEXT)` | `OK` |
| `rewind(SELECTION_START)` | 選択状態で `segment あり` |

全項目が `OK` なら、その結果を Pull Request のマージ判断に使える。`FAIL` が出た場合はマージを中断し、該当の API と検討中の回避策を Pull Request のコメントへ書く。

### バージョン履歴と既知の制約

| バージョン | 変更と制約 |
|---|---|
| v1.1〜v1.3 | `FileIO` を静的に使用。4.7.8 では QML の読み込み自体が失敗する（ダイアログが空になる） |
| v1.4 | `plugin` の id 参照を使用。4.7.8 の ExtensionBuilder 経由では `ReferenceError: plugin is not defined` になる |
| v1.5 | id 参照をやめて実機で成功（7 項目すべて OK）。ただし、ダイアログからのコピーが機能しないことが分かった |
| v1.6（現行） | 取得経路を整理。ダイアログ表示（目視とスクリーンショット用）に加え、`FileIO` がある環境では同じ階層へログを出力し、`MDS-PROBE` の目印を付けた console 出力も行う。4.7.8 で確実な記録方法はスクリーンショットだけである |

### 関連ドキュメント

- 実行結果の記録先とテンプレート: [`docs/compat.md`](../docs/compat.md)
- 実測に基づく制約の一覧（4.7.8 / Windows）: `docs/compat.md` の「記録済みの実行結果」
