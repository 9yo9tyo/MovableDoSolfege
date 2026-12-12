// 移動ド階名 - API 動作確認用プローブ (#1)
// テスト専用。配布物には含めない。
// MuseScore で実行すると、未確認 API の成否をコンソールと画面に出す。
// 実施結果は docs/compat.md へ記録する。
import QtQuick 2.9
import MuseScore 3.0

MuseScore {
    version: "1.0"
    description: "未確認 API の成否を一括記録するプローブ (#1)"
    menuPath: "Plugins.移動ド階名 API プローブ"
    pluginType: "dialog"
    width: 560
    height: 420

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
        outText.text = res.join("\n");
        console.log("=== API プローブ結果 (#1) ===\n" + res.join("\n"));
    }
}
