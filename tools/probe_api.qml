// 移動ド階名 - API 動作確認用プローブ (#1)  v1.2
// テスト専用。配布物には含めない。
// v1.2 の変更
//   - ダイアログを Rectangle + TextArea で構成し直した（v1.1 は直置きの Text が
//    描画されず窓だけ空になるケースがあった）
//   - 結果をダイアログ内の TextArea に表示。テキストとして選択・コピーできる
//     （実行直後に全選択済み。Ctrl+C でコピー）
//   - 同じ内容をテキストログ MovableDoSolfege_probe.log にも書き出す
//   - console.log は MuseScore 4 では通常表示されないため、あてにしない
import QtQuick 2.9
import QtQuick.Controls 2.2
import MuseScore 3.0

MuseScore {
    version: "1.2"
    description: "未確認 API の成否を一括記録するプローブ (#1)。ダイアログ内でコピー可能"
    menuPath: "Plugins.移動ド階名 API プローブ"
    pluginType: "dialog"
    width: 680
    height: 600

    property string lastLogPath: ""   // 書き出せたログのフルパス（空なら出力失敗）

    // MuseScore プラグイン API 提供の FileIO
    FileIO {
        id: logIo
        onError: console.log("移動ド階名プローブ: FileIO エラー")
    }

    //-------------------------------------------------- 環境情報（ログ先頭に記録）
    function envLines() {
        var r = [];
        r.push("実行日時: " + (new Date()).toISOString());
        try { r.push("OS: " + Qt.platform.os); } catch (e) { r.push("OS: 取得失敗"); }

        // バージョン情報。取得経路が複数あるので、動くものを順に試して記録する。
        try { r.push("MuseScore.version: " + MuseScore.version); }
        catch (e1) { r.push("MuseScore.version: 取得失敗"); }
        try { r.push("MuseScore.apiVersion: " + MuseScore.apiVersion); }
        catch (e2) { r.push("MuseScore.apiVersion: 取得失敗"); }
        try { r.push("Qt.application.version: " + Qt.application.version); }
        catch (e3) { r.push("Qt.application.version: 取得失敗"); }

        // スコアの情報（どのファイルで検証したかの記録用）
        try { r.push("スコア名: " + curScore.name); } catch (e5) {}
        try { r.push("スコアの保存バージョン: " + curScore.mscoreVersion); }
        catch (e6) { r.push("スコアの保存バージョン: 取得失敗"); }
        return r;
    }

    //-------------------------------------------------- ログ出力先の候補
    function candidatePaths() {
        var name = "MovableDoSolfege_probe.log";
        var out = [];
        try { out.push(MuseScore.tempPath() + "/" + name); } catch (e1) {}
        try { out.push(MuseScore.tempPath + "/" + name); } catch (e2) {}
        try { out.push(MuseScore.userPath + "/" + name); } catch (e3) {}
        out.push(name); // 相対パス（作業ディレクトリ）
        return out;
    }

    // 候補の先頭から順に書き込み、成功したパスを lastLogPath へ残す
    function writeLog(text) {
        var paths = candidatePaths();
        for (var i = 0; i < paths.length; i++) {
            plugin.lastLogPath = "";
            try {
                logIo.source = paths[i];
                logIo.write(text);
                plugin.lastLogPath = paths[i];
                return true;
            } catch (e) {
                console.log("移動ド階名プローブ: ログ出力の試行に失敗: " + paths[i] + " (" + e + ")");
            }
        }
        return false;
    }

    //-------------------------------------------------- 本体のプローブ
    function probe() {
        var r = [];
        var score = curScore;
        var c = score.newCursor();
        c.rewindToTick(0);

        // Cursor.keySignature
        try { r.push("OK   Cursor.keySignature = " + c.keySignature); }
        catch (e) { r.push("FAIL Cursor.keySignature: " + e); }

        // note.tpc / tpc2 / placement
        c.next();
        if (c.element && c.element.notes && c.element.notes.length) {
            var n = c.element.notes[0];
            try { r.push("OK   note.tpc = " + n.tpc); } catch (e) { r.push("FAIL note.tpc: " + e); }
            try { r.push("OK   note.tpc2 = " + n.tpc2); } catch (e) { r.push("FAIL note.tpc2: " + e); }
            try { r.push("OK   note.placement = " + n.placement); } catch (e) { r.push("FAIL note.placement: " + e); }
        } else {
            r.push("SKIP  音符が見つからず tpc 系を確認できません（スコアを開いて再実行）");
        }

        // c.add(t) と removeElement(): ダミーの譜表テキストを置いて消す
        try {
            var st = newElement(Element.STAFF_TEXT);
            st.text = "移動ド階名プローブ";
            c.add(st);
            r.push("OK   Cursor.add(STAFF_TEXT)");
            try {
                removeElement(st);
                r.push("OK   removeElement(STAFF_TEXT)");
            } catch (e2) { r.push("FAIL removeElement: " + e2); }
        } catch (e) { r.push("FAIL Cursor.add: " + e); }

        // 選択範囲の開始取得（#3 の前提確認）
        try {
            var p = score.newCursor();
            p.rewind(1); // SELECTION_START
            r.push(p.segment ? "OK   rewind(SELECTION_START): segment あり"
                             : "WARN rewind(SELECTION_START): segment なし（非選択の可能性）");
        } catch (e) { r.push("FAIL rewind(SELECTION_START): " + e); }

        return r;
    }

    //-------------------------------------------------- ダイアログ本体
    Rectangle {
        id: panel
        anchors.fill: parent
        color: "transparent"

        Column {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 8

            Row {
                spacing: 8
                Button {
                    id: rerunBtn
                    text: "もう一度実行"
                    onClicked: runProbe()
                }
                Button {
                    text: "全選択（Ctrl+C でコピー）"
                    onClicked: outText.selectAll()
                }
            }

            TextArea {
                id: outText
                width: parent.width
                height: parent.height - rerunBtn.height - 24
                readOnly: true
                wrapMode: TextArea.WrapAnywhere
                font.pixelSize: 12
                selectByMouse: true
                persistentSelection: true
                text: "スコアを開いた状態で「もう一度実行」を押してください。"
            }
        }
    }

    //-------------------------------------------------- 実行
    function runProbe() {
        var res = probe();
        var lines = ["=== 移動ド階名 API プローブ (#1) ==="];
        lines = lines.concat(envLines());
        lines = lines.concat(res);
        lines = lines.concat(["=== プローブ終了 ==="]);

        var text = lines.join("\n");
        var ok = writeLog(text);
        if (ok) {
            text += "\n\n→ テキストログに出力しました: " + plugin.lastLogPath;
        } else {
            text += "\n\n→ テキストログの出力に失敗しました。上のテキストを全選択してコピーしてください。";
        }

        outText.text = text;
        outText.selectAll(); // 実行直後に全選択。Ctrl+C でそのままコピーできる
        console.log(text);   // MuseScore 4 の既定設定では表示されない（代替は上の 2 つ）
    }

    onRun: runProbe()
}
