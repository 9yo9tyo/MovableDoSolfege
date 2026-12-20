// 移動ド階名 - API 動作確認用プローブ (#1)  v1.6
// テスト専用。配布物には含めない。
// v1.6 の変更（v1.5 のダイアログからの Ctrl+C コピーが実機で機能しないため）
//   - 結果の取得経路の基本を「MuseScore 本体のログファイル」へ変更。
//     console.log の出力は MuseScore 本体のログ
//     (%LOCALAPPDATA%/MuseScore/MuseScore4/logs/MuseScore_*.log)
//     に記録される。探しやすくするため全行に "MDS-PROBE" の目印を付ける。
//   - ダイアログへの表示は維持（動作確認と要約の見せる用。コピーは当てにしない）
//   - FileIO は実行時に生成を試み、使える環境だけ QML と同じフォルダへもログ出力
//   - UI は QtQuick 基本要素のみ
import QtQuick 2.9
import MuseScore 3.0

MuseScore {
    version: "1.6"
    description: "未確認 API の成否を一括記録するプローブ (#1)。結果は MuseScore ログとダイアログに出る"
    menuPath: "Plugins.移動ド階名 API プローブ"
    pluginType: "dialog"
    width: 680
    height: 560

    property var  fileIoObj: null
    property string lastLogPath: ""

    function getFileIo() {
        if (fileIoObj !== null) return fileIoObj;
        try {
            fileIoObj = Qt.createQmlObject(
                'import MuseScore 3.0\nFileIO { }\n', this, "dynFileIO");
        } catch (e) {
            fileIoObj = null;
        }
        return fileIoObj;
    }

    function urlToPath(u) {
        var s = "" + u;
        if (s.indexOf("file://") === 0) {
            s = s.replace(/^file:\/\/\/?/, "");
            if (/^\/[A-Za-z]:/.test(s)) s = s.substring(1);
            s = decodeURIComponent(s);
        }
        return s;
    }

    function envLines() {
        var r = [];
        r.push("実行日時: " + (new Date()).toISOString());
        try { r.push("OS: " + Qt.platform.os); } catch (e) { r.push("OS: 取得失敗"); }
        try { r.push("Qt.application.version: " + Qt.application.version); }
        catch (e3) { r.push("Qt.application.version: 取得失敗"); }
        try { r.push("スコア名: " + curScore.name); } catch (e5) {}
        try { r.push("スコアの保存バージョン: " + curScore.mscoreVersion); }
        catch (e6) { r.push("スコアの保存バージョン: 取得失敗"); }
        r.push("FileIO: " + (getFileIo() ? "利用可能（QML 同階層へもログ出力）" : "利用不可（MuseScore ログから取得）"));
        return r;
    }

    function candidatePaths() {
        var name = "MovableDoSolfege_probe.log";
        var out = [];
        try { out.push(urlToPath(Qt.resolvedUrl(name))); } catch (e0) {}
        try { out.push(urlToPath(MuseScore.tempPath() + "/" + name)); } catch (e1) {}
        try { out.push(urlToPath(MuseScore.tempPath + "/" + name)); } catch (e2) {}
        try { out.push(urlToPath(MuseScore.userPath + "/" + name)); } catch (e3) {}
        return out;
    }

    // 候補の保存先を先頭から順に試し、最初に書けた所で成功を返す。
    // 失敗は握りつぶさず、どの経路も書けなかった場合は false を返して
    // 呼び出し側（runProbe）が「ログへ出力できなかった」ことを画面に出す。
    function writeLog(text) {
        var io = getFileIo();
        if (!io) return false;
        var paths = candidatePaths();
        for (var i = 0; i < paths.length; i++) {
            try {
                io.source = paths[i];
                io.write(text);
                lastLogPath = paths[i];
                return true;
            } catch (e) {
                /* この経路には書けなかった。次の候補へフォールバックする */
            }
        }
        return false;
    }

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

    Rectangle {
        anchors.fill: parent
        color: "#2c2d30"

        Column {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 8

            Text {
                color: "#ffffcc"
                font.pixelSize: 13
                width: parent.width
                wrapMode: Text.WrapAnywhere
                text: "結果は MuseScore 本体のログファイルに記録されます。\n"
                    + "ログ: %LOCALAPPDATA%\\MuseScore\\MuseScore4\\logs\\MuseScore_日時.log\n"
                    + "エディタで開き「MDS-PROBE」を検索してください。"
            }

            TextEdit {
                id: outText
                width: parent.width
                height: parent.height - 60
                readOnly: true
                wrapMode: TextEdit.WrapAnywhere
                font.pixelSize: 12
                color: "#ffffff"
                selectByMouse: true
                persistentSelection: true
                text: "スコアを開いた状態で再実行してください。"
            }
        }
    }

    function runProbe() {
        var text = "";
        try {
            var res = probe();
            var lines = ["=== MDS-PROBE START (#1) ==="];
            lines = lines.concat(envLines());
            lines = lines.concat(res);
            lines = lines.concat(["=== MDS-PROBE END ==="]);
            text = lines.join("\n");

            // MuseScore 本体ログへ。各行に目印を付け、検索で引けるようにする
            for (var i = 0; i < lines.length; i++) {
                console.log("MDS-PROBE | " + lines[i]);
            }

            var ok = writeLog(text);
            if (ok) {
                text += "\n\n→ QML 同階層にもログを出力しました: " + lastLogPath;
            } else {
                text += "\n\n→ ファイルへは出力できませんでした。MuseScore 本体のログ（MDS-PROBE で検索）を参照してください。";
            }

            var okN = 0, failN = 0, otherN = 0;
            for (var j = 0; j < res.length; j++) {
                if (res[j].indexOf("OK") === 0) okN++;
                else if (res[j].indexOf("FAIL") === 0) failN++;
                else otherN++;
            }

            outText.text = "API プローブ結果: OK " + okN + " / FAIL " + failN
                         + " / WARN・SKIP " + otherN + "\n\n" + text;
        } catch (eAll) {
            console.log("MDS-PROBE | ERROR " + eAll);
            outText.text = "プローブの実行中にエラー: " + eAll + "\n\n" + text;
        }
    }

    onRun: runProbe()
}
