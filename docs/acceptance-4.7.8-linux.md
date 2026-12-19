# MuseScore 実機受け入れ確認（development.md 5.2）— MuseScore Studio 4.7.8 / Linux

`docs/development.md` の 5.2（共通の確認項目）を、画面のある MuseScore Studio 4.7.8 上で実行した記録です。
GUI の操作は自動化（Xvfb + xdotool）で行い、ダイアログのスクリーンショットとコンソール出力を採取しました。

## 環境

| 項目 | 値 |
|---|---|
| 記録日 | 2026-12-18 |
| OS | Ubuntu 24.04.5 LTS（x86_64）、表示は Xvfb 1600x1000 |
| MuseScore | MuseScore Studio 4.7.8（build f40e076）、公式 AppImage（x86_64） |
| プラグイン | `MovableDoSolfege.qml` version 4.8（main の内容）を `~/Documents/MuseScore4/Plugins/MovableDoSolfege/` に配置 |
| 検証スコア | `test/fixtures/check_score.musicxml`（6 小節・2 段・調号 ♯2 → ♭1 → なし） |
| 実行方法 | プラグインの管理で有効化 → プラグイン → MovableDoSolfege |

スクリーンショットはリポジトリには置かず、Issue #1 のコメントに添付する（下表の「証跡」列はそのファイル名）。

## 結果（development.md 5.2）

| # | 項目 | 判定 | 確認内容 | 証跡 |
|---|---|---|---|---|
| 1 | プラグインが一覧に出る | OK | 未設定（Disabled）に `MovableDoSolfege` version 4.8 として表示され、Enable で有効化できた。有効化後はメニューに項目が出る | `01-plugin-manager.png`, `02-plugin-enabled.png` |
| 2 | ダイアログが開く | OK | 設定項目がすべて表示され、スクロールできる | `03-dialog.png` |
| 3 | 方式が 3 択 | OK | アメリカ式 / 松下式 / 日本式 の 3 つのみ。既定はアメリカ式 | `04-system-3choices.png` |
| 4 | 方式で有効・無効が変わる | 修正後 OK | 当初は松下式でも有効だった（実装 `enabled: cbSystem.currentIndex !== 2`）。`index === 0` に修正し、アメリカ式でのみ開けることを再確認。松下式では値が「松下式（エチュード）」に切り替わったうえでグレー表示になる | `05-accstyle-japanese.png`, `26-accstyle-fixed.png` |
| 5 | 位置が上下に切り替わる | OK | 譜表の下で付与 → 位置を上に変えて再実行 → 上側に付き直した | `07-applied-below.png`, `08-applied-above.png` |
| 6 | 文字サイズが反映される | OK | 同じ範囲を 8 pt と 12 pt で付与し直し、表示サイズが大きくなることを確認 | `15-font-8pt.png`, `16-font-12pt.png` |
| 7 | 調号が読めている | OK | 区間ごとに 二長調（♯2）/ へ長調（♭1）/ イ短調（調号なし）と判定 | `09-apply-console.png` |
| 8 | 長短の判定が正しい | 一部確認 | 3 区間の判定と確度（88% / 53% / 86%）は出た。正解データとの照合は未実施 | `09-apply-console.png` |
| 9 | 判定理由が読める | OK | ダイアログ内コンソールに「区間 1（0 拍〜）: 二長調（88%）」形式で出力 | `09-apply-console.png` |
| 10 | 転調に追随する | OK | 1 回の実行で 3 区間を検出し、区間ごとに別の調で付与 | `08-applied-above.png`, `09-apply-console.png` |
| 11 | 和音の扱い | 一部確認 | 「和音の全構成音に付ける」で m3 の和音が構成音ぶん縦に並んだ（re / la / sol）。4 択の切り替え比較は未実施 | `07-applied-below.png` |
| 12 | 声部の扱い | OK | 2 声部のスコア（`test/fixtures/voices_tie.musicxml`）で「全声部」オン=8 個、オフ=5 個（上声部のみ） | `17-voices-on.png`, `18-voices-off.png` |
| 13 | タイの省略 | OK | タイで結ばれた 2 小節目の G は 1 回だけ付与（8 個 = タイ後半を除いた数）。ただし「タイでつながれた 1 件を省略」というログ行は出なかった | `17-voices-on.png` |
| 14 | 削除の単独実行 | OK | 「テキスト候補 101 件 / 一致 89 件 / 除外 12 件」「削除成功 89 件 / 対象 89 件」「所要 4 ms」 | `10-delete-console.png`, `11-after-delete.png` |
| 15 | 階名以外を削除しない | OK | モード 1（階名らしいテキストだけ）で、`pizz.` / `cresc.` は残り階名だけが消えた。調名（`D-Dur / 二長調` など）も 12 件除外され残る | `22-delete-mode1.png` |
| 16 | テンポ・強弱が残る | OK | モード 2（範囲内の譜表テキストをすべて）で `pizz.` / `cresc.` は消えるが、テンポ記号（♩=96）と強弱（`mf`）は残った | `23-delete-mode2.png` |
| 17 | アンドゥが操作ごとに戻る | 一部 OK（既知の制限） | 付与だけなら Undo 1 回で階名・調名とも戻る（確認済み）。削除 → 付与 → Undo（削除を戻す）→ Undo の順では、2 回目で調名だけが消え、階名が残ったまま Undo が使えなくなる。`removeElement()` で消した要素を undo が復元すると、以前のコマンドが保持していた要素参照と一致しなくなるためで、README の「既知の制限」に記載した。コマンド名は `移動ド階名: 付与` / `移動ド階名: 削除` に変更 | `12-undo-menu.png`, `13-undo1.png`, `14-undo2.png`, `27-undo-command-name.png` |
| 18 | 選択範囲が反映される | OK | 2〜3 小節を選択して実行 → 選択区間のみ処理（処理範囲 tick 1920〜3840 / 選択あり）、付与 4 件 | `19-selection.png`, `19-selection-console.png` |
| 19 | 移調楽器 | OK | B♭ クラリネットで、記譜表示では ロ短調（39%）、コンサートピッチ表示に切り替えると イ短調（45%）と、表示中の調に追随した | `20-clarinet.png`, `24-concert-pitch.png` |
| 20 | 打楽器段 | OK | 打楽器段を含むスコアでエラーにならず 8 件付与（すべて `do`。意味のある階名にはならないため「和音には付けない」等での回避が必要） | `21-percussion.png` |

## Issue #1「優先確認項目」への回答

| 項目 | 結果 |
|---|---|
| `note.tpc` の取得 | OK（F♯→`fi` / G♭→`se`、C♯→`di` / D♭→`ra` と異名同音が別名になった） |
| `Cursor.keySignature` の値 | OK（調号 ♯2 / ♭1 / なし を区間判定に反映） |
| `removeElement()` による譜表テキスト削除 | OK（89 件削除、4 ms） |
| `c.add(t)` による調名配置 | OK（五線上部に `D-Dur / 二長調` 等を表示） |
| `placement` の反映 | OK（下 → 上 の切り替えが反映） |
| `fontSize` の反映 | OK（8 pt → 12 pt の切り替えが表示に反映） |
| 選択範囲の開始・終了取得 | OK（選択区間のみ処理、tick 1920〜3840） |
| 複数段・複数声部・和音・タイ | 複数段 OK、和音 OK、複数声部 OK（全声部オン/オフで件数が変わる）、タイ OK（後半を省略） |

## 追加検証用のスコア（2026-12-18 追加）

| ファイル | 用途 |
|---|---|
| `test/fixtures/voices_tie.musicxml` | 2 声部・小節をまたぐタイ（#12 / #13） |
| `test/fixtures/clarinet.musicxml` | B♭ クラリネット（記譜 ♯2）（#19） |
| `test/fixtures/percussion.musicxml` | 打楽器段（#20） |
| `test/fixtures/accidentals_text.musicxml` | 異名同音（F♯/G♭・C♯/D♭）と `pizz.` / `cresc.` / テンポ / 強弱（#15 / #16 / note.tpc） |

## 観測事項

- MuseScore 4.7.8 では Extension ビューア経由で実行される。起動時に
  `WARN InteractiveUriRegister::meta | URI musescore://extensions/... is not registered` と
  `WARN ExtensionViewerDialog does not have a property called action` が出るが、動作に影響は見られない。
- プラグインの `console.log` は MuseScore 本体のログには出ず、ダイアログ内のコンソール欄にのみ出る。
  `development.md` 5.1 が指す「プラグインクリエイター」は 4.x には無い。
- スコアを閉じて開き直した直後にプラグインを再実行したところ、`mscore4portable` が
  セグメンテーションフォルトで終了した（1 回のみ、再現条件は未確定）。
- 以上の結果は画面のある MuseScore Studio 4.7.8（Linux）でのもので、Windows / macOS は未実施。

## 統合版（dist）の事前スクリーニング — 2026-12-18

`tools/build_dist.js` が生成する単一 QML（`dist/MovableDoSolfege.qml`）を、MuseScore Studio 4.7.8（Linux / Xvfb）で実行した記録です。**エージェントによる自動操作の事前スクリーニング**であり、合否の確定は Windows 実機での人間確認（Issue #13 フェーズ3）で行います。

- 使用ブランチ: `feat/13-dist-build`
- dist: `MovableDoSolfege.qml`（`debugMode: false`、`lib/textmatch.js` を結合済み）
- 検証スコア: `test/fixtures/check_score.musicxml`

| # | 操作 | 結果 |
|---|---|---|
| 1 | プラグインを実行 | ダイアログが設定項目つきで開く（空・不表示なし） |
| 2 | 削除を実行（階名らしいテキストだけ） | 実行でき、`処理範囲: tick 0〜11521 / 選択なし` を表示。テキスト未記入のため削除 0 件 |
| 3 | 付与を実行 | 判定 3 区間（二長調 88% / へ長調 53% / イ短調 86%）、階名と調名を書き込み |
| 4 | 譜面の目視 | 転調 2 回（D-Dur → F-Dur → a-Moll）に追随。タイで結ばれた音は後半に付かず、m3 の和音は構成音ぶん縦に並び、2 段とも処理されている |
| 5 | 編集 → Undo | 1 回で付与（階名・調名）がまとめて戻る。メニュー表示は `Undo '移動ド階名: 付与'` |
| 6 | もう一度付与 | 手順 3 と同じ状態に戻る（冪等） |

**この版で見つけて直した不具合**: 当初の dist はダイアログが出なかった。原因は注入ブロックを `MuseScore {` の直後（`id: plugin` より前）に置いていたことで、ルートオブジェクトの末尾へ移して解消した。再発防止として `tools/build_dist.js` の静的チェックと `tests/build_dist.test.js` に「注入は `id: plugin` より後ろ」を追加している。

**未確認（人間の Windows 実機で実施）**: Windows 特有の表示・フォント・スクリーンショット取得、およびリリース zip からの配置。
