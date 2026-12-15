// 移動ド階名 - API 動作確認用プローブ (#1)  v1.4
// テスト専用。配布物には含めない。
// v1.4 の変更（v1.3 の FileIO が原因で QML 全体の読み込みが失敗していたため）
//   - FileIO を静的宣言しない。実行時に Qt.createQmlObject で生成を試み、
//     使える環境だけログファイルへ書き出す（MuseScore Studio 4.7.8 では
//     「FileIO is not a type」のためログ出力は不可。ダイアログからのコピーで代替）
//   - 出力先は probe_api.qml と同じフォルダ（Qt.resolvedUrl で解決）を最優先にする
//   - UI は QtQuick 基本要素のみ（TextEdit は選択・コピー可能。Controls に依存しない）
//   - 実行直後に結果を全選択する。Ctrl+C でそのままコピーできる
import QtQuick 2.9
import MuseScore 3.0

MuseScore {
    version: "1.4"
    description: "未確認 API の成否を一括記録するプローブ (#1)。結果をダイアログに表示してコピーできる"
    menuPath: "Plugins.移動ド階名 API プローブ"
    pluginType: "dialog"
    width: 680
    height: 560

    property var  _fileIo: null      // 遅延生成した FileIO（無ければ null）
    property string lastLogPath: ""  // 書き出せたログのフルパス

    //-------------------------------------------------- FileIO の遅延生成
    // FileIO が無い環境（例: MuseScore Studio 4.7.8）では null を返す。
    function fileIoObject() {
        if (plugin._fileIo !== null) return plugin._fileIo;
        try {
            plugin._fileIo = Qt.createQmlObject(
                'import MuseScore 3.0\nFileIO { }\n', plugin, "dynFileIO");
        } catch (e) {
            plugin._fileIo = null;
        }
        return plugin._fileIo;
    }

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

    //-------------------------------------------------- 環境情報（結果の先頭に記録）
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
        r.push("FileIO: " + (fileIoObject() ? "利用可能（ログ出力あり）" : "この環境では利用不可（ダイアログからコピー）"));
        return r;
    }

    //-------------------------------------------------- ログ出力先の候補
    // 最優先は probe_api.qml 自身と同じフォルダ。以降は代替候補。
    function candidatePaths() {
        var name = "MovableDoSolfege_probe.log";
        var out = [];
        try { out.push(urlToPath(Qt.resolvedUrl(name))); } catch (e0) {}
        try { out.push(urlToPath(MuseScore.tempPath() + "/" + name)); } catch (e1) {}
        try { out.push(urlToPath(MuseScore.tempPath + "/" + name)); } catch (e2) {}
        try { out.push(urlToPath(MuseScore.userPath + "/" + name)); } catch (e3) {}
        return out;
    }

    function writeLog(text) {
        var io = fileIoObject();
        if (!io) return false;
        var paths = candidatePaths();
        for (var i = 0; i < paths.length; i++) {
            try {
                io.source = paths[i];
                io.write(text);
                plugin.lastLogPath = paths[i];
                return true;
            } catch (e) {}
        }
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

    //-------------------------------------------------- ダイアログ（基本要素のみ）
    Rectangle {
        anchors.fill: parent
        color: "#2c2d30"

        Column {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 8

            Text {
                color: "#ffffff"
                font.pixelSize: 13
                text: "下のテキストを選択してコピーしてください（実行直後に全選択済み。Ctrl+C でコピー）"
            }

            TextEdit {
                id: outText
                width: parent.width
                height: parent.height - 32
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

    //-------------------------------------------------- 実行
    function runProbe() {
        var text = "";
        try {
            var res = probe();
            var lines = ["=== 移動ド階名 API プローブ (#1) ==="];
            lines = lines.concat(envLines());
            lines = lines.concat(res);
            lines = lines.concat(["=== プローブ終了 ==="]);
            text = lines.join("\n");

            var ok = writeLog(text);
            if (ok) {
                text += "\n\n→ テキストログにも出力しました: " + plugin.lastLogPath;
            }

            var okN = 0, failN = 0, otherN = 0;
            for (var i = 0; i < res.length; i++) {
                if (res[i].indexOf("OK") === 0) okN++;
                else if (res[i].indexOf("FAIL") === 0) failN++;
                else otherN++;
            }
            outText.text = text;
            outText.selectAll(); // 実行直後に全選択。Ctrl+C でそのままコピーできる
            console.log(text);
        } catch (eAll) {
            outText.text = "プローブの実行中にエラー: " + eAll + "\n\n" + text;
            outText.selectAll();
        }
    }

    onRun: runProbe()
}
