# MuseScore 実機受け入れ確認（README 10.2）— MuseScore Studio 4.7.8 / Linux

`README.md` の 10.2（共通の確認項目）を、画面のある MuseScore Studio 4.7.8 上で実行した記録です。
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

スクリーンショットは Issue #1 のコメントに添付（ファイル名は下表の「証跡」列）。

## 結果（README 10.2）

| # | 項目 | 判定 | 確認内容 | 証跡 |
|---|---|---|---|---|
| 1 | プラグインが一覧に出る | OK | 未設定（Disabled）に `MovableDoSolfege` version 4.8 として表示され、Enable で有効化できた。有効化後はメニューに項目が出る | `01-plugin-manager.png`, `02-plugin-enabled.png` |
| 2 | ダイアログが開く | OK | 設定項目がすべて表示され、スクロールできる | `03-dialog.png` |
| 3 | 方式が 3 択 | OK | アメリカ式 / 松下式 / 日本式 の 3 つのみ。既定はアメリカ式 | `04-system-3choices.png` |
| 4 | 方式で有効・無効が変わる | 相違あり | 日本式では「変化音の書き方」がグレーで開かない（OK）。松下式では有効のままで、選択肢が松下式用に切り替わる（README の「アメリカ式のときのみ有効」と不一致）。実装は `enabled: cbSystem.currentIndex !== 2` | `05-accstyle-japanese.png`, `06-accstyle-matsushita.png` |
| 5 | 位置が上下に切り替わる | OK | 譜表の下で付与 → 位置を上に変えて再実行 → 上側に付き直した | `07-applied-below.png`, `08-applied-above.png` |
| 6 | 文字サイズが反映される | 未確認 | 文字サイズのコンボが自動操作で開かず、12 pt を選べなかった | — |
| 7 | 調号が読めている | OK | 区間ごとに 二長調（♯2）/ へ長調（♭1）/ イ短調（調号なし）と判定 | `09-apply-console.png` |
| 8 | 長短の判定が正しい | 一部確認 | 3 区間の判定と確度（88% / 53% / 86%）は出た。正解データとの照合は未実施 | `09-apply-console.png` |
| 9 | 判定理由が読める | OK | ダイアログ内コンソールに「区間 1（0 拍〜）: 二長調（88%）」形式で出力 | `09-apply-console.png` |
| 10 | 転調に追随する | OK | 1 回の実行で 3 区間を検出し、区間ごとに別の調で付与 | `08-applied-above.png`, `09-apply-console.png` |
| 11 | 和音の扱い | 一部確認 | 「和音の全構成音に付ける」で m3 の和音が構成音ぶん縦に並んだ（re / la / sol）。4 択の切り替え比較は未実施 | `07-applied-below.png` |
| 12 | 声部の扱い | 未確認 | 2 声部を入力したスコアでの確認は未実施 | — |
| 13 | タイの省略 | 未確認 | コンソールの該当行を捕捉できなかった | — |
| 14 | 削除の単独実行 | OK | 「テキスト候補 101 件 / 一致 89 件 / 除外 12 件」「削除成功 89 件 / 対象 89 件」「所要 4 ms」 | `10-delete-console.png`, `11-after-delete.png` |
| 15 | 階名以外を削除しない | 一部確認 | 除外 12 件は調名（`<font size="11">D-Dur / 二長調</font>` など）で、削除後も残った。`pizz.` / `cresc.` はフィクスチャに無く未確認 | `10-delete-console.png`, `11-after-delete.png` |
| 16 | テンポ・強弱が残る | 未確認 | フィクスチャにテンポ・強弱を入れていない | — |
| 17 | アンドゥが操作ごとに戻る | 相違あり | 編集履歴には「Plugin edit」1 件として出るが、実測では 付与 が 2 コマンド（階名と調名）に分かれる。削除→付与の順で実行後、Undo 1 回で削除が戻り（階名復活）、Undo 2 回で調名だけが消え、以降 Undo が無効なのに階名が残った | `12-undo-menu.png`, `13-undo1.png`, `14-undo2.png` |
| 18 | 選択範囲が反映される | 未確認 | 範囲選択した状態での実行は未実施 | — |
| 19 | 移調楽器 | 未確認 | B♭ クラリネットのパートでの確認は未実施 | — |
| 20 | 打楽器段 | 未確認 | 打楽器段を含むスコアでの確認は未実施 | — |

## Issue #1「優先確認項目」への回答

| 項目 | 結果 |
|---|---|
| `note.tpc` の取得 | 未確認（異名同音の区別を突き合わせる検証をしていない） |
| `Cursor.keySignature` の値 | OK（調号 ♯2 / ♭1 / なし を区間判定に反映） |
| `removeElement()` による譜表テキスト削除 | OK（89 件削除、4 ms） |
| `c.add(t)` による調名配置 | OK（五線上部に `D-Dur / 二長調` 等を表示） |
| `placement` の反映 | OK（下 → 上 の切り替えが反映） |
| `fontSize` の反映 | 未確認 |
| 選択範囲の開始・終了取得 | 未確認 |
| 複数段・複数声部・和音・タイ | 複数段 OK（2 段とも付与）、和音 OK、複数声部・タイは未確認 |

## 観測事項

- MuseScore 4.7.8 では Extension ビューア経由で実行される。起動時に
  `WARN InteractiveUriRegister::meta | URI musescore://extensions/... is not registered` と
  `WARN ExtensionViewerDialog does not have a property called action` が出るが、動作に影響は見られない。
- プラグインの `console.log` は MuseScore 本体のログには出ず、ダイアログ内のコンソール欄にのみ出る。
  README 10.1 が指す「プラグインクリエイター」は 4.x には無い。
- スコアを閉じて開き直した直後にプラグインを再実行したところ、`mscore4portable` が
  セグメンテーションフォルトで終了した（1 回のみ、再現条件は未確定）。
- 以上の結果は画面のある MuseScore Studio 4.7.8（Linux）でのもので、Windows / macOS は未実施。
