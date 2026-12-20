// 移動ド階名 プラグイン - テキスト照合ロジック
// #6（単一QMLからの分離）の第 1 弾として MovableDoSolfege.qml から切り出した。
// QML 側: import "lib/textmatch.js" as TextMatchLib
// Node 側: tests/textmatch.test.js が require して回帰テストを行う (#4)。
//
// 構文は var / function の ES5 構文で統一（本体 QML と揃える）。let / const は
// MuseScore Studio 4.7.8 で動作確認済みだが、QML 側と書き方を揃えるため使わない (#21)。

// 削除対象の判定に使う「階名らしい文字列」の集合（3 方式すべて＋変化記号）。
// 1 文字音名（C / A / B / H）は含めない (#2)。削除する場合は riskySingle と
// 明示モードで扱う。
function buildSolfegeSet() {
    var set = {};
    var jp = ["ハ", "ニ", "ホ", "ヘ", "ト", "イ", "ロ"];
    var de = ["ド", "レ", "ミ", "ファ", "ソ", "ラ", "シ"];
    var am = ["do", "re", "mi", "fa", "sol", "la", "ti",
              "di", "ri", "fi", "si", "li", "ra", "me", "se", "le", "te"];
    var i, k, marks;
    for (i = 0; i < jp.length; i++) {
        set[jp[i]] = 1;
        set["嬰" + jp[i]] = 1;
        set["変" + jp[i]] = 1;
        set["重嬰" + jp[i]] = 1;
        set["重変" + jp[i]] = 1;
    }
    for (i = 0; i < de.length; i++) {
        set[de[i]] = 1;
        for (k = 1; k <= 2; k++) {
            marks = "";
            for (var m = 0; m < k; m++) marks += "♯";
            set[de[i] + marks] = 1;
            marks = "";
            for (var n = 0; n < k; n++) marks += "♭";
            set[de[i] + marks] = 1;
        }
    }
    for (i = 0; i < am.length; i++) set[am[i]] = 1;
    // 拡張シラブル（mii / tii / de / fe）
    var amExt = ["mii", "tii", "de", "fe"];
    for (i = 0; i < amExt.length; i++) set[amExt[i]] = 1;
    // 松下式のシラブル（so / ro / ma / sa / lo / ta）
    var mat = ["so", "ro", "ma", "sa", "lo", "ta"];
    for (i = 0; i < mat.length; i++) set[mat[i]] = 1;
    // 音名として書かれたテキスト（2 文字以上。1 文字音名は riskySingle に分離 → #2）
    var notes = ["C♯", "D♯", "E♯", "F♯", "G♯", "A♯", "B♯",
                 "C♭", "D♭", "E♭", "F♭", "G♭", "A♭", "B♭",
                 "C♯♯", "D♯♯", "E♯♯", "F♯♯", "G♯♯", "A♯♯", "B♯♯",
                 "C♭♭", "D♭♭", "E♭♭", "F♭♭", "G♭♭", "A♭♭", "B♭♭",
                 "Cis", "Dis", "Eis", "Fis", "Gis", "Ais", "His",
                 "Ces", "Des", "Es", "Fes", "Ges", "As",
                 "Cisis", "Disis", "Eisis", "Fisis", "Gisis", "Aisis", "Hisis",
                 "Ceses", "Deses", "Eses", "Feses", "Geses", "Asas", "Heses"];
    for (i = 0; i < notes.length; i++) set[notes[i]] = 1;
    return set;
}

// 1 文字音名（C / A / B / H など）。譜表テキスト・和音記号・運指などと
// 衝突して誤削除の恐れがあるため、既定の削除候補から外す (#2)。
function buildRiskySingle() {
    var s = {};
    var singles = ["C", "D", "E", "F", "G", "A", "B", "H"];
    for (var i = 0; i < singles.length; i++) s[singles[i]] = 1;
    return s;
}

// 要素から取り出した文字列からリッチテキストのタグを落として実文字列にする
// （例: <font size="8"/>do → do）
function stripMarkup(str) {
    if (!str) return "";
    var v = "" + str;
    v = v.replace(/<[^>]*>/g, "");
    v = v.replace(/&lt;/g, "<").replace(/&gt;/g, ">");
    v = v.replace(/&quot;/g, "\"").replace(/&#39;/g, "'").replace(/&amp;/g, "&");
    v = v.replace(/\u00a0/g, " ");
    return v;
}

// 階名の 1 要素を判定する。変化記号を落としても集合に載るなら階名とみなす。
// set を省略した場合は既定の集合を使う。配布用の単一ファイル（dist）では
// 呼び出し側が set を渡さない形に書き換わるため、省略を許す（#13 回帰）。
function isSolfegeWord(w, set) {
    if (!set) set = buildSolfegeSet();
    var q = w.replace(/^\s+|\s+$/g, "");
    if (q.length === 0) return false;
    if (set[q] === 1) return true;
    var n = q.replace(/^[嬰変]+/, "").replace(/[♯♭#b]+$/, "");
    if (n.length === 0 || n === q) return false;
    return set[n] === 1;
}

// 階名として解釈できる文字列か（前後の空白は無視）。
// 和音の全構成音を 1 つにまとめた表記（例: ハ・ホ・ト）も受け付ける。
function isSolfegeText(str, set) {
    if (!set) set = buildSolfegeSet();
    if (!str) return false;
    var t = str.replace(/^\s+|\s+$/g, "");
    if (t.length === 0) return false;
    if (isSolfegeWord(t, set)) return true;
    if (t.indexOf("・") > 0) {
        var parts = t.split("・");
        if (parts.length < 2) return false;
        for (var i = 0; i < parts.length; i++) {
            if (!isSolfegeWord(parts[i], set)) return false;
        }
        return true;
    }
    return false;
}

// Node.js のテストから require できるようにする（QML 実行時は module が無いため無視される）
if (typeof module !== "undefined" && typeof module.exports !== "undefined") {
    module.exports = {
        buildSolfegeSet: buildSolfegeSet,
        buildRiskySingle: buildRiskySingle,
        stripMarkup: stripMarkup,
        isSolfegeWord: isSolfegeWord,
        isSolfegeText: isSolfegeText
    };
}
