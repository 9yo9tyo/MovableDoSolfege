// 移動ド階名 - API 動作確認用プローブ (#1)
// テスト専用。配布物には含めない。
// MuseScore で実行すると、未確認 API の成否を「ダイアログ・コンソール・テキストログ」の
// 3 箇所へ出力する。コンソールがコピーできない環境でも、ログファイルからそのまま
// docs/compat.md へ転記できる。
// ログ先頭には実行環境（日時・OS・バージョン情報）を記録する。
import QtQuick 2.9
import MuseScore 3.0

MuseScore {
    version: "1.1"
    description: "未確認 API の成否を一括記録するプローブ (#1)。結果はテキストログにも書き出す"
    menuPath: "Plugins.移動ド階名 API プローブ"
    pluginType: "dialog"
    width: 640
    height: 560

    property string logPath: ""     // 書き出せたログのフルパス（空なら出力失敗）
    property string logNote: ""

    // MuseScore プラグイン API 提供の FileIO（QFile ラッパー）
    FileIO {
        id: logIo
        onError: {
            plugin.logNote = "FileIO エラー";
            console.log("移動ド階名プローブ: FileIO エラー (arguments=" + arguments + ")");
        }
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
        try { r.push("プラグイン自身の version: " + version); }
        catch (e4) { r.push("プラグイン自身の version: 取得失敗"); }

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

    // 候補の先頭から順に書き込み、成功したパスを logPath へ残す
    function writeLog(text) {
        var paths = candidatePaths();
        for (var i = 0; i < paths.length; i++) {
            plugin.logPath = "";
            plugin.logNote = "";
            try {
                logIo.source = paths[i];
                logIo.write(text);
                plugin.logPath = paths[i];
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

    Text {
        id: outText
        anchors.fill: parent
        anchors.margins: 12
        wrapMode: Text.WrapAnywhere
        font.pixelSize: 12
        text: "スコアを開いた状態で再実行してください。"
    }

    onRun: {
        var res = probe();
        var lines = ["=== 移動ド階名 API プローブ (#1) ==="];
        lines = lines.concat(envLines());
        lines = lines.concat(res);
        lines = lines.concat(["=== プローブ終了 ==="]);

        var text = lines.join("\n");
        var ok = writeLog(text);

        var disp = text;
        if (ok) {
            disp += "\n\n→ ログを出力しました: " + plugin.logPath;
        } else {
            disp += "\n\n→ ログの出力に失敗しました。画面をスクリーンショットに撮ってください。";
        }
        if (plugin.logNote !== "") disp += "\n※ " + plugin.logNote;

        outText.text = disp;
        console.log(text);
    }
}
