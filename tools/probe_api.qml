// 移動ド階名 - API 動作確認用プローブ (#1)  v1.3
// テスト専用。配布物には含めない。
// v1.3 の変更
//   - ログを「probe_api.qml と同じフォルダ」へ出力する（最優先。Qt.resolvedUrl で
//     自分自身の置かれたディレクトリを特定する）
//   - 失敗時は MuseScore 一時フォルダ → ユーザーフォルダ → 相対パスの順に試す
//   - ダイアログの UI を最小構成（Rectangle + Text のみ。Controls を使わない）にして
//     描画失敗を排除した。ダイアログには出力先パスと結果の要約だけを出す
//   - 結果の全文はログファイルからコピーする（ダイアログはコピー不可の Text のため）
//   - console.log は MuseScore 4 では通常表示されないため、あてにしない
import QtQuick 2.9
import MuseScore 3.0

MuseScore {
    version: "1.3"
    description: "未確認 API の成否を一括記録するプローブ (#1)。結果をテキストログへ書き出す"
    menuPath: "Plugins.移動ド階名 API プローブ"
    pluginType: "dialog"
    width: 680
    height: 520

    property string lastLogPath: ""   // 書き出せたログのフルパス（空なら出力失敗）
    property string lastLogHint: ""   // 失敗時に次に試してほしい場所の案内

    FileIO { id: logIo }

    //-------------------------------------------------- url → プラットフォームのパス
    function urlToPath(u) {
        var s = "" + u;
        if (s.indexOf("file://") === 0) {
            s = s.replace(/^file:\/\/\/?/, "");
            if (/^\/[A-Za-z]:/.test(s)) s = s.substring(1); // Windows の "/C:/..." 対策
            s = decodeURIComponent(s);
        }
        return s;
    }

    //-------------------------------------------------- 環境情報（ログ先頭に記録）
    function envLines() {
        var r = [];
        r.push("実行日時: " + (new Date()).toISOString());
        try { r.push("OS: " + Qt.platform.os); } catch (e) { r.push("OS: 取得失敗"); }
        try { r.push("MuseScore.version: " + MuseScore.version); }
        catch (e1) { r.push("MuseScore.version: 取得失敗"); }
        try { r.push("MuseScore.apiVersion: " + MuseScore.apiVersion); }
        catch (e2) { r.push("MuseScore.apiVersion: 取得失敗"); }
        try { r.push("Qt.application.version: " + Qt.application.version); }
        catch (e3) { r.push("Qt.application.version: 取得失敗"); }
        try { r.push("スコア名: " + curScore.name); } catch (e5) {}
        try { r.push("スコアの保存バージョン: " + curScore.mscoreVersion); }
        catch (e6) { r.push("スコアの保存バージョン: 取得失敗"); }
        return r;
    }

    //-------------------------------------------------- ログ出力先の候補
    // 最優先は probe_api.qml 自身と同じフォルダ（Qt.resolvedUrl で解決）。
    // 以降は MuseScore 一時フォルダ → ユーザーフォルダ → 相対パス。
    function candidatePaths() {
        var name = "MovableDoSolfege_probe.log";
        var out = [];
        try { out.push(urlToPath(Qt.resolvedUrl(name))); } catch (e0) {}
        try { out.push(urlToPath(MuseScore.tempPath() + "/" + name)); } catch (e1) {}
        try { out.push(urlToPath(MuseScore.tempPath + "/" + name)); } catch (e2) {}
        try { out.push(urlToPath(MuseScore.userPath + "/" + name)); } catch (e3) {}
        out.push(name); // 相対パス（最後の手段）
        return out;
    }

    function tryWrite(path, text) {
        try {
            logIo.source = path;
            logIo.write(text);
            return true;
        } catch (e) {
            return false;
        }
    }

    function writeLog(text) {
        var paths = candidatePaths();
        var failed = [];
        for (var i = 0; i < paths.length; i++) {
            plugin.lastLogPath = "";
            if (tryWrite(paths[i], text)) {
                plugin.lastLogPath = paths[i];
                return true;
            }
            failed.push(paths[i]);
        }
        plugin.lastLogHint = "出力を試した場所:\n  " + failed.join("\n  ");
        return false;
    }

    //-------------------------------------------------- 本体のプローブ
    function probe() {
        var r = [];
        var score = curScore;
        var c = score.newCursor();
        c.rewindToTick(0);

        try { r.push("OK   Cursor.keySignature = " + c.keySignature); }
        catch (e) { r.push("FAIL Cursor.keySignature: " + e); }

        c.next();
        if (c.element && c.element.notes && c.element.notes.length) {
            var n = c.element.notes[0];
            try { r.push("OK   note.tpc = " + n.tpc); } catch (e) { r.push("FAIL note.tpc: " + e); }
            try { r.push("OK   note.tpc2 = " + n.tpc2); } catch (e) { r.push("FAIL note.tpc2: " + e); }
            try { r.push("OK   note.placement = " + n.placement); } catch (e) { r.push("FAIL note.placement: " + e); }
        } else {
            r.push("SKIP  音符が見つからず tpc 系を確認できません（スコアを開いて再実行）");
        }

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

        try {
            var p = score.newCursor();
            p.rewind(1); // SELECTION_START
            r.push(p.segment ? "OK   rewind(SELECTION_START): segment あり"
                             : "WARN rewind(SELECTION_START): segment なし（非選択の可能性）");
        } catch (e) { r.push("FAIL rewind(SELECTION_START): " + e); }

        return r;
    }

    //-------------------------------------------------- ダイアログ（最小構成）
    Rectangle {
        anchors.fill: parent
        color: "#2c2d30"

        Text {
            id: outText
            anchors.fill: parent
            anchors.margins: 16
            color: "#ffffff"
            font.pixelSize: 13
            wrapMode: Text.WrapAnywhere
            text: "実行中です…"
        }
    }

    //-------------------------------------------------- 実行
    function runProbe() {
        var summary = "";
        try {
            var res = probe();
            var lines = ["=== 移動ド階名 API プローブ (#1) ==="];
            lines = lines.concat(envLines());
            lines = lines.concat(res);
            lines = lines.concat(["=== プローブ終了 ==="]);
            var text = lines.join("\n");

            var ok = writeLog(text);
            if (ok) {
                summary = "ログを出力しました。\n\n" + plugin.lastLogPath
                        + "\n\nこのファイルを開いて結果をコピーし、docs/compat.md へ転記してください。";
            } else {
                summary = "ログの出力に失敗しました。\n" + plugin.lastLogHint
                        + "\n\nフォルダに書き込み権限がない可能性があります。"
                        + "probe_api.qml をデスクトップなど書き込める場所へ移して再実行してください。";
            }

            // 要約（OK/FAIL の件数）もダイアログに出す
            var okN = 0, failN = 0, warnN = 0;
            for (var i = 0; i < res.length; i++) {
                if (res[i].indexOf("OK") === 0) okN++;
                else if (res[i].indexOf("FAIL") === 0) failN++;
                else warnN++;
            }
            outText.text = "API プローブ結果: OK " + okN + " / FAIL " + failN
                         + " / WARN・SKIP " + warnN + "\n\n" + summary;
            console.log(text);
        } catch (eAll) {
            outText.text = "プローブの実行中にエラー: " + eAll;
        }
    }

    onRun: runProbe()
}
