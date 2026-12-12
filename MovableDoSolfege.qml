// 移動ド階名  Movable-Do Solfege
// MuseScore 4 (MuseScore Studio 4.x) 用 QML プラグイン
//
// 調号を基準に各音符の音階上の位置（度数）を求め、階名を譜表テキストとして
// 自動で書き込みます。階名の方式は アメリカ式 / 松下式 / 日本式（すべて移動ド）。
// 初期値は アメリカ式・譜表の下・8 pt。
//
// 操作は 2 つあり、どちらも単独で実行・単独で取り消せる（Ctrl+Z 1 回）。
//   操作 1（削除）  範囲を決める → テキストを集める → 階名だけに絞る → 1 コマンドで消す
//   操作 2（付与）  範囲を決める → 調を決める → 階名を置く → 調名を五線上部へ書く
// 削除と付与を 1 回の実行に混ぜない理由
//   削除は要素によっては消し切れない場合がある。混ぜると、消し残しの上へ
//   新しい階名が重なり、二重・三重の表示になる。先に削除し、結果を確認してから付与する。
//   付与の操作は既存のテキストを変更しない。
// 付与の置き方
//   単音は譜表テキスト（STAFF_TEXT）。和音の全構成音モードは音ごとのテキスト
//   （FINGERING）として縦に積み、置けない環境では「ハ・ホ・ト」形式へ退避する。
//
// 長短調の判定（24 調の経路探索）
//   調号だけでは長短が決まらないため、区間ごとに 24 調（長調 12 + 短調 12）の
//   証拠点を出し、区間をまたぐ遷移コストを引いたうえで、合計が最大になる調の
//   並びを Viterbi で選ぶ。確度は forward-backward の周辺確率である。
//     証拠: 終止のバス音 3.0 / 主音上の 3 度 2.0 / 導音 1.5 /
//           度数分布と調プロファイルの相関 1.5 / 冒頭の主音 1.0 / V→I 終止 1.0
//     遷移: 同一 0 / 関係調 0.8 / 平行調 1.6 / 五度圏 0.9×距離（上限 4.0）
//     調号: 書かれた調号とのずれ 1 つにつき 2.0（上限 6.0）
//   「転調のしやすさ」（弱 0.5 / 中 1.0 / 強 1.8）は遷移コスト全体に掛かる。
//   音符のない区間は証拠 0 とし、前後の区間から継承して確度 0 で表示する。
//   「調」で長調・短調・主音を明示した場合は経路探索をせず、区間ごとに即決する。
//
// 既存テキストの削除
//   1: 階名らしいテキストだけ削除（UI の既定）
//   2: 範囲内の譜表テキストをすべて削除
//   削除は「削除を実行」で単独に行い、付与とはコマンドを分ける（上記）。
//
// アメリカ式の変化音
//   標準の 17 シラブル（di ri fi si li / ra me se le te）では
//   ミ♯・シ♯・ド♭・ファ♭ の 4 音に名前がない。この 4 音は
//   mi♯=fa♭ / ti♯=do♭ の 2 対の異名同音なので、異名同音での回避もできない。
//   そこで ♯ は母音 i（mi・ti は i を重ねて mii・tii）、♭ は母音 e
//   （re のみ慣用の ra、do・fa は de・fe）という拡張規則を既定とした。
//   重変化（♯♯ / ♭♭）はシラブルを変えず記号を 1 つ併記する。
//   このほか、松下耕『合唱のためのエチュード』導入書の方式（松下式）を選べる。
//   幹音は do re mi fa so la ti、♯ は母音 i、♭ は母音 a（re と la だけ o）。
//   本書に定義のない do♭ / mi♯ / fa♭ / ti♯ は同音異名の幹音で代用する。
//
// 構成（保守用の目次）
//   定義データ        … 音名・シラブル・調プロファイル・削除判定の集合
//   配色              … テーマ検出と色トークン
//   調整値            … マジックナンバーの一元化
//   診断ログ          … dbg / diag（挙動には影響しない）
//   UI                … 設定項目と 2 つの実行ボタン
//   本体処理          … readConfig / resolveRange / buildDecisions /
//                       collectRemovalTargets / removeExisting / applySolfege
//   走査              … forEachChord（和音）と collectTextsBySegment（テキスト）
//   音の収集          … collectNotes
//   調の判定          … buildRegions / autoDecisions / viterbiPath / aggregate / evaluate
//   既存テキスト削除  … 収集・判定・削除・結果表示
//   表記変換          … TPC・音名・シラブル
//=============================================================================

import QtQuick 2.9
import QtQuick.Controls 2.2
import QtQuick.Layouts 1.2
import MuseScore 3.0

MuseScore {
    id: plugin
    version: "4.8"
    description: "調号を基準に移動ド階名を音符へ自動付与（アメリカ式／松下式／日本式）。長短調は自動判定"
    menuPath: "Plugins.移動ド階名"
    pluginType: "dialog"
    width: 520
    height: 880

    //===========================================================  定義データ
    readonly property var tonicLabels: [
        "ハ (C)", "ニ (D)", "ホ (E)", "ヘ (F)", "ト (G)", "イ (A)", "ロ (B)",
        "嬰ヘ (F♯)", "嬰ハ (C♯)", "変ロ (B♭)", "変ホ (E♭)", "変イ (A♭)",
        "変ニ (D♭)", "変ト (G♭)", "変ハ (C♭)"
    ]
    readonly property var tonicTpc: [14, 16, 18, 13, 15, 17, 19, 20, 21, 12, 11, 10, 9, 8, 7]

    // 階名（移動ド）: 主音を添字 0 とする 7 音
    readonly property var syllables: ({
        american: ["do", "re", "mi", "fa", "sol", "la", "ti"],
        mat:      ["do", "re", "mi", "fa", "so", "la", "ti"],   // 松下式（5 度は so）
        japanese: ["ハ", "ニ", "ホ", "ヘ", "ト", "イ", "ロ"]
    })
    // 標準の 17 シラブル（欠落あり = null）
    readonly property var amRaised:  ["di", "ri", null, "fi", "si", "li", null]
    readonly property var amLowered: [null, "ra", "me", null, "se", "le", "te"]
    // 拡張規則による全 21 音（♯=i / ♭=e、mi♯ ti♯ は i を重ねる）
    readonly property var amRaisedFull:  ["di", "ri", "mii", "fi", "si", "li", "tii"]
    readonly property var amLoweredFull: ["de", "ra", "me", "fe", "se", "le", "te"]
    // 松下耕『合唱のためのエチュード』導入書の方式（do re mi fa so la ti）。
    // ♯ は母音 i、♭ は母音 a（re と la だけ母音 o）。do♭ / mi♯ / fa♭ / ti♯ は
    // 本書に定義がないため、同音異名の幹音で代用する（do♭=ti, mi♯=fa, fa♭=mi, ti♯=do）。
    readonly property var matBase:    ["do", "re", "mi", "fa", "so", "la", "ti"]
    readonly property var matRaised:  ["di", "ri", "fa", "fi", "si", "li", "do"]
    readonly property var matLowered: ["ti", "ro", "ma", "mi", "sa", "lo", "ta"]
    readonly property var degreeFifths: [0, 2, 4, -1, 1, 3, 5]

    // Krumhansl-Kessler の調プロファイル（12 音の重み）
    readonly property var ksMajor: [6.35, 2.23, 3.48, 2.33, 4.38, 4.09, 2.52, 5.19, 2.39, 3.66, 2.29, 2.88]
    readonly property var ksMinor: [6.33, 2.68, 3.52, 5.38, 2.60, 3.53, 2.54, 4.75, 3.98, 2.69, 3.34, 3.17]

    // 削除対象の判定に使う「階名らしい文字列」の集合（3 方式すべて＋変化記号）
    readonly property var solfegeSet: (function () {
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
        // 松下式のシラブル（so / ro / ma / sa / lo / ta）。di などは上で登録済み。
        var mat = ["so", "ro", "ma", "sa", "lo", "ta"];
        for (i = 0; i < mat.length; i++) set[mat[i]] = 1;
        // 音名として書かれたテキスト（Cis / H など 2 文字以上）も対象に含める。
        // 1 文字音名（C / A / B / H）は riskySingle に分離し、既定では削除しない (#2)。
        var notes = [
                     "C♯", "D♯", "E♯", "F♯", "G♯", "A♯", "B♯",
                     "C♭", "D♭", "E♭", "F♭", "G♭", "A♭", "B♭",
                     "C♯♯", "D♯♯", "E♯♯", "F♯♯", "G♯♯", "A♯♯", "B♯♯",
                     "C♭♭", "D♭♭", "E♭♭", "F♭♭", "G♭♭", "A♭♭", "B♭♭",
                     "Cis", "Dis", "Eis", "Fis", "Gis", "Ais", "His",
                     "Ces", "Des", "Es", "Fes", "Ges", "As",
                     "Cisis", "Disis", "Eisis", "Fisis", "Gisis", "Aisis", "Hisis",
                     "Ceses", "Deses", "Eses", "Feses", "Geses", "Asas", "Heses"];
        for (i = 0; i < notes.length; i++) set[notes[i]] = 1;
        return set;
    })()

    //===========================================================  配色
    // ダイアログの背景色はアプリのテーマが決める。ここでは文字色だけを合わせる。
    // 検出は 3 経路を順に試し、どれも失敗したら「自動」はライト扱いにする。
    property var  sysPalette: null
    property int  detectedDark: -1        // -1=不明 / 0=ライト / 1=ダーク
    property int  themeChoice: 1          // 0=自動 / 1=ダーク / 2=ライト（既定はダーク）
    property string detectPath: ""        // 検出に使った経路（自動の内訳表示用）

    function luminance(c) {
        var col = c;
        if (typeof col === "string") {
            // "#rrggbb" を 0..1 に分解
            var h = col.replace("#", "");
            if (h.length === 3) h = h[0] + h[0] + h[1] + h[1] + h[2] + h[2];
            if (h.length >= 6) {
                return (parseInt(h.substr(0, 2), 16) * 0.2126
                      + parseInt(h.substr(2, 2), 16) * 0.7152
                      + parseInt(h.substr(4, 2), 16) * 0.0722) / 255;
            }
            return -1;
        }
        try { return 0.2126 * col.r + 0.7152 * col.g + 0.0722 * col.b; } catch (e) {}
        return -1;
    }

    function detectTheme() {
        if (detectedDark >= 0) return detectedDark;

        // 経路 1: SystemPalette（Controls 1.x）。色を数値で返すので一番確実。
        var vers = ["1.5", "1.4", "1.2"];
        for (var i = 0; i < vers.length; i++) {
            try {
                sysPalette = Qt.createQmlObject(
                    "import QtQuick.Controls " + vers[i] + "\nSystemPalette { colorGroup: SystemPalette.Active }",
                    plugin, "sysPal");
                var w = sysPalette.window;
                var l = luminance(w);
                if (l >= 0) {
                    detectedDark = (l < 0.5) ? 1 : 0;
                    detectPath = "SystemPalette " + vers[i] + " window=" + w;
                    return detectedDark;
                }
            } catch (e1) { sysPalette = null; }
        }

        // 経路 2: アプリのパレット（実装によっては露出しない）
        try {
            var pw = Qt.application.palette.window;
            var l2 = luminance(pw);
            if (l2 >= 0) {
                detectedDark = (l2 < 0.5) ? 1 : 0;
                detectPath = "application.palette window=" + pw;
                return detectedDark;
            }
        } catch (e2) {}

        // 経路 3: 判定できない。MuseScore 4 の既定はダークテーマなのでダーク扱いにする。
        detectedDark = 1;
        detectPath = "検出できず（ダーク扱い）";
        return detectedDark;
    }

    function isDark() {
        if (themeChoice === 1) return true;
        if (themeChoice === 2) return false;
        return detectTheme() === 1;
    }

    readonly property color colText:    isDark() ? "#e9e9e9" : "#1a1a1a"
    readonly property color colDim:     isDark() ? "#a8a8a8" : "#5a5a5a"
    readonly property color colHeading: isDark() ? "#ffffff" : "#000000"
    readonly property color colWarn:    isDark() ? "#ffcf6b" : "#8a5300"
    readonly property color colAccent:  isDark() ? "#7ee2a8" : "#0b6e4f"
    readonly property color colLine:    isDark() ? "#4f4f4f" : "#cfcfcf"

    function themeLabel() {
        if (themeChoice === 1) return "ダーク（固定）";
        if (themeChoice === 2) return "ライト（固定）";
        var d = detectTheme();
        return "自動 → " + (d === 1 ? "ダーク" : "ライト");
    }

    property string statusText: ""

    //===========================================================  調整値
    // 数値の直書きを避け、意味のある名前で 1 か所に集める。
    readonly property int    tpcBaseNote: 14      // ハ長調の主音 TPC
    readonly property real   ticksPerBeat: 480    // 4 分音符あたりの tick
    readonly property int    logListLimit: 40     // コンソールへ列挙する上限
    readonly property int    dryListLimit: 20     // 画面へ列挙する上限

    // モード番号の直書きを避けるための対応表（UI の並び順と一致させる）
    readonly property var keyModes:   ({ auto: 0, major: 1, minor: 2, manual: 3 })
    readonly property var chordModes: ({ top: 0, bottom: 1, none: 2, all: 3 })

    // 判定の配点。README の点数表と 1 対 1 で対応する。
    readonly property var scoreWeights: ({
        cadenceBass:        3.0,   // 終止のバス音が主音
        cadenceTonicInChord: 1.5,  // 終止和音に主音を含む
        thirdDegree:        2.0,   // 主音上の 3 度
        leadingTone:        1.5,   // 導音の出現量
        profile:            1.5,   // 度数分布の相関
        openingTonic:       1.0,   // 冒頭に主音
        dominantCadence:    1.0    // V→I 終止
    })
    readonly property real leadTimeBase: 0.03     // 導音の飽和基準（総音長比）
    readonly property real leadDetailMin: 0.05    // 導音をログに出す下限
    readonly property real thirdDetailMin: 0.3    // 3 度をログに出す下限

    // --- 調の経路探索（Viterbi）---
    readonly property var majorFifths: ([0, -5, 2, -3, 4, -1, -6, 1, -4, 3, -2, 5])
    readonly property real emitBeatUnits: 16.0    // 証拠が満点になる拍数（4/4 で 4 小節）
    readonly property var  transitionStrength: ([0.5, 1.0, 1.8])  // 弱 / 中 / 強
    readonly property real transAlpha: 0.9        // 五度圏距離 1 あたりのコスト
    readonly property real transMax: 4.0          // 遷移コストの上限
    readonly property real transRelative: 0.8     // 関係調（同じ調号）
    readonly property real transParallel: 1.6     // 平行調（同じ主音）
    readonly property real ksGamma: 2.0           // 調号のずれ 1 あたりのコスト
    readonly property real ksPenaltyMax: 6.0      // 調号コストの上限
    readonly property int  keyStates: 24          // 長調 12 + 短調 12

    //===========================================================  診断ログ
    // 挙動には影響しない。不要になったら false にするだけで全ログが止まる。
    readonly property bool debugMode: true

    // 計測用のバッファ。削除操作の結果を statusText に出す。
    // console がアプリログに残らない環境でも、画面から読めるようにするためのもの。
    // 初期値は freshDiag() に一本化する（リテラルの二重管理を避ける）。
    property var diag: ({})

    function freshDiag() {
        return {
            range: "",
            usedPath: "未実行",
            cand: 0,          // 収集したテキスト候補
            matched: 0,       // 削除対象として採用した件数
            excluded: [],     // 階名でないとして除外したもの
            rangeOk: false,   // 予備経路（範囲選択）の成否
            elemTotal: 0,
            failedAt: -1,
            failedText: "",
            failedType: -1,
            removeMs: 0
        };
    }

    function diagReset() {
        plugin.diag = freshDiag();
    }

    // 不可視文字を目で見えるようにする（前後の空白・改行・タブ）
    // 前後の空白は文字を落とさず「·」へ置き換える。落とすと何件目かを見失う。
    function visibleText(t) {
        var v = (t === null || t === undefined) ? "" : String(t);
        if (v.length === 0) return "(空)";
        v = v.replace(/\r/g, "\\r").replace(/\n/g, "\\n").replace(/\t/g, "\\t");
        v = v.replace(/^ +/, function (m) { return new Array(m.length + 1).join("·"); });
        v = v.replace(/ +$/, function (m) { return new Array(m.length + 1).join("·"); });
        return "[" + v + "]";
    }
    function dbg(msg) {
        if (!plugin.debugMode) return;
        console.log("移動ド階名: " + msg);
    }

    //=================================================================  UI
    Flickable {
        id: flick
        anchors.fill: parent
        contentWidth: width
        contentHeight: rootCol.height + 28
        clip: true

        Column {
            id: rootCol
            x: 14
            y: 14
            width: flick.width - 28
            spacing: 7

            Text {
                text: "移動ド階名"
                color: plugin.colHeading
                font.pointSize: 15
                font.bold: true
            }
            Text {
                width: rootCol.width
                wrapMode: Text.WordWrap
                color: plugin.colDim
                text: "調号を基準に、音符の音階上の位置を階名として譜表テキストで書き込みます。"
            }

            Rectangle { width: rootCol.width; height: 1; color: plugin.colLine }

            Row {
                spacing: 8
                Text { text: "階名の方式"; color: plugin.colText; width: 130; anchors.verticalCenter: parent.verticalCenter }
                ComboBox {
                    id: cbSystem
                    width: 270
                    onActivated: plugin.syncAccStyle()
                    model: [
                        "アメリカ式   do re mi fa sol la ti",
                        "松下式       do re mi fa so la ti",
                        "日本式       ハ ニ ホ ヘ ト イ ロ"
                    ]
                    currentIndex: 0
                }
            }

            Row {
                spacing: 8
                Text { text: "調"; color: plugin.colText; width: 130; anchors.verticalCenter: parent.verticalCenter }
                ComboBox {
                    id: cbMode
                    width: 270
                    model: [
                        "自動判定（長短を推定）",
                        "調号から長調として解釈",
                        "調号から短調として解釈",
                        "主音を手動で指定"
                    ]
                    currentIndex: 0
                }
            }
            Row {
                spacing: 8
                Text { text: "主音（手動）"; color: plugin.colText; width: 130; anchors.verticalCenter: parent.verticalCenter }
                ComboBox {
                    id: cbTonic
                    width: 160
                    model: plugin.tonicLabels
                    currentIndex: 0
                    enabled: cbMode.currentIndex === 3
                }
            }
            CheckBox {
                id: ckLaMinor
                text: "短調は「ラ基準」（関係長調を do と読む）"
                checked: false
                enabled: cbMode.currentIndex === 2
            }
            Row {
                spacing: 8
                Text { text: "転調のしやすさ"; color: plugin.colText; width: 130; anchors.verticalCenter: parent.verticalCenter }
                ComboBox {
                    id: cbTransition
                    width: 200
                    model: ["弱（調号に従う）", "中（標準）", "強（転調を許す）"]
                    currentIndex: 1
                    enabled: cbMode.currentIndex === 0
                }
            }

            Rectangle { width: rootCol.width; height: 1; color: plugin.colLine }

            Row {
                spacing: 16
                Text { text: "位置"; color: plugin.colText; width: 130; anchors.verticalCenter: parent.verticalCenter }
                RadioButton { id: rbAbove; text: "譜表の上" }
                RadioButton { id: rbBelow; text: "譜表の下"; checked: true }
            }

            Row {
                spacing: 8
                Text { text: "和音の扱い"; color: plugin.colText; width: 130; anchors.verticalCenter: parent.verticalCenter }
                ComboBox {
                    id: cbChord
                    width: 230
                    model: ["最高音に付ける", "最低音に付ける", "和音には付けない",
                            "和音の全構成音に付ける"]
                    currentIndex: 3
                }
            }

            Row {
                spacing: 8
                Text { text: "文字サイズ"; color: plugin.colText; width: 130; anchors.verticalCenter: parent.verticalCenter }
                ComboBox {
                    id: cbSize
                    width: 120
                    // 和音の全構成音モードでは縦積みになるため、選択肢は 12 pt までとする
                    model: ["8 pt", "10 pt", "12 pt"]
                    currentIndex: 0
                }
            }

            CheckBox {
                id: ckVoices
                text: "全声部に付ける（オフなら上声部のみ）"
                checked: true
            }
            CheckBox {
                id: ckTied
                text: "タイでつながれた音符は省略する"
                checked: true
            }
            CheckBox {
                id: ckAcc
                text: "変化音（半音階）に ♯ / ♭ などを付ける"
                checked: true
            }
            Row {
                spacing: 8
                Text { text: "変化音の書き方"; color: plugin.colText; width: 130; anchors.verticalCenter: parent.verticalCenter }
                ComboBox {
                    id: cbAccStyle
                    width: 300
                    model: [
                        "統一シラブル（mii / tii / de / fe）",
                        "♯ / ♭ を併記（標準の 17 シラブル）",
                        "松下式（エチュード） do re mi fa so la ti"
                    ]
                    currentIndex: 0
                    enabled: cbSystem.currentIndex !== 2
                }
            }
            CheckBox {
                id: ckVerbose
                text: "判定理由をコンソールに出力する"
                checked: true
            }

            Rectangle { width: rootCol.width; height: 1; color: plugin.colLine }

            Row {
                spacing: 8
                Text { text: "配色"; color: plugin.colText; width: 130; anchors.verticalCenter: parent.verticalCenter }
                ComboBox {
                    id: cbTheme
                    width: 200
                    model: ["自動", "ダーク", "ライト"]
                    currentIndex: 1
                    onCurrentIndexChanged: plugin.themeChoice = currentIndex
                }
                Text {
                    width: 200
                    wrapMode: Text.WordWrap
                    color: plugin.colDim
                    anchors.verticalCenter: parent.verticalCenter
                    text: plugin.themeLabel()
                }
            }
            Text {
                width: rootCol.width
                color: plugin.colHeading
                font.pointSize: 11
                font.bold: true
                text: "1. 既存の階名を削除する"
            }
            Text {
                width: rootCol.width
                wrapMode: Text.WordWrap
                color: plugin.colDim
                font.pointSize: 8
                text: "付与とは別の操作です。先に削除し、そのあとで付与してください。"
            }
            Row {
                spacing: 8
                Text { text: "対象"; color: plugin.colText; width: 130; anchors.verticalCenter: parent.verticalCenter }
                ComboBox {
                    id: cbRemove
                    width: 280
                    model: [
                        "階名らしいテキストだけ",
                        "範囲内の譜表テキストをすべて"
                    ]
                    currentIndex: 0
                }
            }
            Row {
                spacing: 10
                Button {
                    text: "削除を実行"
                    onClicked: plugin.runRemove()
                }
                Text {
                    width: 220
                    wrapMode: Text.WordWrap
                    color: plugin.colWarn
                    font.pointSize: 8
                    text: "取り消しは Ctrl+Z 1 回。"
                }
            }

            Rectangle { width: rootCol.width; height: 1; color: plugin.colLine }

            //---- 2. 付与（独立した操作） ----
            Text {
                width: rootCol.width
                color: plugin.colHeading
                font.pointSize: 11
                font.bold: true
                text: "2. 階名を付与する"
            }
            Text {
                width: rootCol.width
                wrapMode: Text.WordWrap
                color: plugin.colDim
                font.pointSize: 8
                text: "既存テキストの削除は行いません。重ねたくない場合は 1 を先に実行してください。"
            }
            Row {
                spacing: 10
                Button {
                    text: "付与を実行"
                    onClicked: plugin.runApply()
                }
                Text {
                    width: 220
                    wrapMode: Text.WordWrap
                    color: plugin.colWarn
                    font.pointSize: 8
                    text: "取り消しは Ctrl+Z 1 回。"
                }
            }

            Rectangle { width: rootCol.width; height: 1; color: plugin.colLine }

            Text {
                width: rootCol.width
                wrapMode: Text.WordWrap
                color: plugin.colDim
                font.pointSize: 8
                text: "範囲を選択していればその範囲だけ、なければスコア全体を処理します。自動判定は調号が変わるまでを 1 区間として行います。"
            }

            Text {
                id: lblStatus
                width: rootCol.width
                wrapMode: Text.WordWrap
                color: plugin.colAccent
                text: plugin.statusText
            }

            Row {
                spacing: 10
                Button {
                    text: "閉じる"
                    onClicked: plugin.closeDialog()
                }
            }
        }
    }

    //===========================================================  ダイアログを閉じる
    // MuseScore 4 の拡張ダイアログでは、QML エンジンの quit() 信号に受け手が
    // 接続されていないため Qt.quit() は無効（ログに "no receivers connected" が出る）。
    // 先に MuseScore API の quit() を試し、無ければ Qt.quit() に退避する。
    function closeDialog() {
        var closed = false;
        try {
            if (typeof quit === "function") {
                quit();
                closed = true;
            }
        } catch (e) {
            console.log("移動ド階名: quit() に失敗: " + e);
        }
        if (!closed) {
            try {
                Qt.quit();
            } catch (e2) {
                console.log("移動ド階名: Qt.quit() に失敗: " + e2);
            }
        }
        console.log("移動ド階名: 閉じるを要求（quit=" + closed + "）");
    }

    // 方式を切り替えたとき、変化音の書き方をその方式の既定へ合わせる。
    //   アメリカ式 → 統一シラブル / 松下式 → 松下式 / 日本式 → 変化音の選択なし
    function syncAccStyle() {
        if (cbSystem.currentIndex === 1) {
            cbAccStyle.currentIndex = 2;          // 松下式
        } else if (cbAccStyle.currentIndex === 2) {
            cbAccStyle.currentIndex = 0;          // 松下式から戻ったときは統一シラブルへ
        }
    }

    //===========================================================  本体処理
    // 設定を 1 つのオブジェクトにまとめる。UI への参照はここだけに閉じ込める。
    function readConfig() {
        return {
            system:     ["american", "mat", "japanese"][cbSystem.currentIndex],
            modeIdx:    cbMode.currentIndex,
            manualTpc:  plugin.tonicTpc[cbTonic.currentIndex],
            laMinor:    ckLaMinor.checked,
            transition: cbTransition.currentIndex,   // 0=弱 / 1=中 / 2=強
            below:      rbBelow.checked,
            chordMode:  cbChord.currentIndex,
            allVoices:  ckVoices.checked,
            skipTied:   ckTied.checked,
            withAcc:    ckAcc.checked,
            accStyle:   cbAccStyle.currentIndex,
            verbose:    ckVerbose.checked,
            // コンボは 0 始まり、removeMode は 1=階名らしいもの / 2=すべて
            removeMode:  cbRemove.currentIndex + 1,
            fontPt:     [8, 10, 12][cbSize.currentIndex]
        };
    }

    // スコア末尾の tick を求める。
    // Score.lastSegment が null を返す場合があり、そのまま使うと
    // endTick = 0 になって範囲が空になる（何も拾えず、削除も付与も実行されない）。
    function scoreEndTick(score) {
        var t = 0;
        try {
            if (score.lastSegment && score.lastSegment.tick >= 0) {
                t = score.lastSegment.tick + 1;
            }
        } catch (e1) {}
        if (t <= 0) {
            try {
                var lm = score.lastMeasure;
                if (lm && lm.lastSegment) t = lm.lastSegment.tick + 1;
            } catch (e2) {}
        }
        if (t <= 0) {
            try {
                var c = score.newCursor();
                c.rewindToTick(0);
                while (c.segment) { t = c.tick + 1; c.next(); }
            } catch (e3) {}
        }
        return t;
    }

    // 処理範囲を決める（選択が無ければスコア全体）
    function resolveRange() {
        var score = curScore;
        var r = {
            startStaff: 0,
            endStaff:   score.nstaves - 1,
            startTick:  0,
            endTick:    scoreEndTick(score),
            scoreEnd:   scoreEndTick(score),
            hasSelection: false,
            valid: true,          // 処理を続行してよいか (#3)
            failReason: ""
        };

        var probe = score.newCursor();
        probe.rewind(1); // SELECTION_START
        if (!probe.segment) return r;

        r.startStaff = probe.staffIdx;
        r.startTick = probe.tick;
        r.hasSelection = true; // 選択の先頭セグメントが取れた時点で選択あり（tick===0 も選択に数える）
        probe.rewind(2); // SELECTION_END
        r.endStaff = probe.staffIdx;
        var endT = probe.tick;
        if (endT > r.startTick) {
            r.endTick = endT;
        }
        if (r.startStaff > r.endStaff) {
            var tmp = r.startStaff; r.startStaff = r.endStaff; r.endStaff = tmp;
        }
        // 範囲が空・逆行・範囲外なら処理を中止する（スコア全体へ広げない）。
        // 意図的な全スコア処理は「選択なし」の経路が担う (#3)。
        if (!(r.endTick > r.startTick) || r.startStaff < 0 || r.endStaff >= score.nstaves
                || r.startTick < 0 || r.endTick > r.scoreEnd) {
            r.valid = false;
            r.failReason = "選択範囲の取得に失敗しました (start=" + r.startTick
                           + ", end=" + r.endTick + ", staff=" + r.startStaff + "\u301c" + r.endStaff + ")";
            dbg(r.failReason);
        }
        return r;
    }

    // 区間ごとの調を決める
    function buildDecisions(cfg, range, notes) {
        var regions = (cfg.modeIdx === plugin.keyModes.manual)
            ? [{ ks: 0, startTick: range.startTick, endTick: range.endTick }]
            : buildRegions(curScore, range.startStaff, range.startTick, range.endTick);

        if (cfg.modeIdx === plugin.keyModes.auto) {
            return autoDecisions(regions, notes, cfg);
        }
        var out = [];
        for (var i = 0; i < regions.length; i++) {
            var d = forcedDecision(regions[i], cfg);
            d.startTick = regions[i].startTick;
            d.endTick = regions[i].endTick;
            out.push(d);
        }
        return out;
    }

    // 削除対象を集める。主経路はセグメント走査、予備が範囲選択。
    // 音符付随のテキストもセグメント走査で一緒に拾うため、経路は 1 本である。
    function collectRemovalTargets(cfg, range) {
        var found = collectTextsBySegment(range.startTick, range.endTick,
                                          range.startStaff, range.endStaff, cfg.removeMode);
        plugin.diag.usedPath = "セグメント走査";
        if (found.length === 0) {
            dbg("セグメント走査で候補が得られなかったため、範囲選択を試します。");
            found = collectTextsInRange(range.startTick, range.endTick,
                                        range.startStaff, range.endStaff, cfg.removeMode);
            plugin.diag.usedPath = "範囲選択（予備）";
        }
        return found;
    }

    // 削除を実行する。付与とは独立した操作として単独で呼ぶ。
    // 直接のモデル操作（removeElement）で 1 つのコマンドにまとめる。
    // 要素ごとに cmd("delete") を呼ぶ方式は 1 件あたり約 1 秒かかり実用にならない。
    function removeExisting(targets) {
        var t0 = new Date().getTime();
        var removed = removeElements(targets);
        plugin.diag.removeMs = new Date().getTime() - t0;
        return removed;
    }

    // 階名を付与し、判定した調を五線上部へ書く。付与だけを 1 つの編集コマンドにまとめる。
    function applySolfege(cfg, range, decisions) {
        var count = 0;
        var tiedSkips = 0;
        var keyCount = 0;
        var voiceCount = cfg.allVoices ? 4 : 1;

        curScore.startCmd();
        try {
            forEachChord(range.startTick, range.endTick, range.startStaff, range.endStaff, voiceCount,
                function (c, chord) {
                    var dec = decisionAt(decisions, c.tick);
                    if (!dec || dec.tonicTpc === null) return;

                    var idxList = chordNoteIndices(chord, cfg.chordMode);
                    var perNote = isPerNoteMode(cfg.chordMode, chord);
                    var joined = [];

                    for (var i = 0; i < idxList.length; i++) {
                        var note = chord.notes[idxList[i]];
                        if (cfg.skipTied && isTied(note)) { tiedSkips++; continue; }

                        var syl = syllableFor(note, dec.tonicTpc, cfg);
                        if (perNote) {
                            if (addNoteText(note, syl, cfg)) count++;
                            else joined.push(syl);
                        } else {
                            addStaffText(c, syl, cfg);
                            count++;
                        }
                    }
                    // 音符付随テキストを置けない環境向けの退避（例: ハ・ホ・ト）
                    if (joined.length > 0) {
                        addStaffText(c, joined.join("・"), cfg);
                        count++;
                    }
                });
            // 判定した調を五線上部へ書く
            keyCount = addKeyBanners(range, decisions);
        } catch (err) {
            console.log("移動ド階名: 実行中にエラー: " + err);
        }
        curScore.endCmd();
        return { count: count, tiedSkips: tiedSkips, keys: keyCount };
    }

    // 削除操作の結果表示（計測結果つき）
    // console がアプリログに残らない環境向けに、判断材料をすべて画面へ出す。
    function removalReport(targets, removed) {
        var d = plugin.diag;
        var L = [];

        L.push("=== 削除の結果 ===");
        L.push("処理範囲: " + d.range);
        L.push("収集経路: " + d.usedPath);
        L.push("テキスト候補 " + d.cand + " 件 / 一致 " + d.matched
               + " 件 / 除外 " + d.excluded.length + " 件");
        for (var i = 0; i < d.excluded.length && i < plugin.dryListLimit; i++) {
            var e = d.excluded[i];
            L.push("  除外 type " + e.type + " " + visibleText(e.text));
        }
        if (d.excluded.length > plugin.dryListLimit) {
            L.push("  … 他 " + (d.excluded.length - plugin.dryListLimit) + " 件");
        }

        L.push("");
        L.push("削除成功: " + removed + " 件 / 対象 " + targets.length + " 件"
               + (removed < targets.length
                  ? "（" + (targets.length - removed) + " 件は削除できませんでした）" : ""));
        if (removed < targets.length && d.failedAt >= 0) {
            L.push("  最初の失敗: " + (d.failedAt + 1) + " 件目 型 " + d.failedType
                   + " " + visibleText(d.failedText));
        }
        L.push("削除の所要時間: " + d.removeMs + " ms"
               + (targets.length > 0
                  ? "（1 件あたり " + (d.removeMs / targets.length).toFixed(1) + " ms）" : ""));

        L.push("");
        L.push("=== 対象一覧（先頭 " + plugin.dryListLimit + " 件） ===");
        for (var q = 0; q < targets.length && q < plugin.dryListLimit; q++) {
            var tq = -1;
            try { tq = targets[q].type; } catch (eT) { tq = -1; }
            L.push("  ・type " + tq + " " + visibleText(textOf(targets[q])));
        }
        if (targets.length > plugin.dryListLimit) {
            L.push("  … 他 " + (targets.length - plugin.dryListLimit) + " 件");
        }
        return L.join("\n");
    }

    // 実行後の画面表示
    function buildStatusLines(decisions, count, tiedSkips, keys) {
        var lines = [];
        for (var i = 0; i < decisions.length; i++) {
            var d = decisions[i];
            var head = (decisions.length > 1)
                ? ("区間 " + (i + 1) + "（" + beatsOf(d.startTick) + " 拍〜）: ")
                : "判定: ";
            lines.push(head + d.label + "（" + Math.round(d.confidence * 100) + "%）");
        }
        lines.push(count + " 個の階名を付与しました。");
        lines.push("既存テキストには触れていません。");
        if (keys > 0) lines.push("調名を五線上部に " + keys + " 件書き込みました。");
        if (tiedSkips > 0) lines.push("タイでつながれた " + tiedSkips + " 件を省略。");
        lines.push("取り消すには Ctrl+Z（macOS は ⌘Z）。削除と付与は別の操作のため、必要なら 2 回。");
        return lines.join("\n");
    }


    // 実行の入口。処理の各段階は関数に分けてある。
    // 両方の操作で共通の前処理（スコア確認・計測初期化・範囲決定）
    function beginOperation() {
        diagReset();
        var cfg   = readConfig();
        var range = resolveRange();
        plugin.diag.range = "tick " + range.startTick + "〜" + range.endTick
            + " / 段 " + range.startStaff + "〜" + range.endStaff
            + " / nstaves " + curScore.nstaves
            + " / スコア末尾 " + range.scoreEnd
            + (range.hasSelection ? " / 選択あり" : " / 選択なし");
        if (range.valid === false) {
            plugin.statusText = "範囲取得失敗: " + range.failReason
                + "\n削除・付与は実行しませんでした。スコア全体への処理は、範囲を選択しない状態で実行してください。";
            return { cfg: cfg, range: range, aborted: true };
        }
        return { cfg: cfg, range: range };
    }

    function scoreReady() {
        plugin.statusText = "";
        if (typeof curScore === "undefined" || !curScore) {
            plugin.statusText = "スコアが開かれていません。";
            return false;
        }
        return true;
    }

    //===========================================================  操作 1: 削除
    // 付与とは完全に独立した操作。単独で完結し、単独で取り消せる。
    function runRemove() {
        if (!scoreReady()) return;

        var ctx   = beginOperation();
        var cfg   = ctx.cfg;
        var range = ctx.range;
        if (ctx.aborted) return; // 範囲取得失敗時は何もしない (#3)

        var targets = collectRemovalTargets(cfg, range);
        var removed = removeExisting(targets);
        dbg("削除対象 " + targets.length + " 件 / 実際に削除 " + removed + " 件");

        // 残存確認: 削除後にもう一度集め、消え残った要素を数える。
        // ここが 0 以外なら、その型と文字列を画面に出す（原因究明用）。
        var left = [];
        try { left = collectRemovalTargets(cfg, range); } catch (eLeft) { left = []; }

        var report = removalReport(targets, removed);
        if (left.length > 0) {
            report += "\n※ 削除後に " + left.length + " 件が残っています。";
            for (var q = 0; q < left.length && q < 5; q++) {
                var lt = -1;
                try { lt = left[q].type; } catch (eT) { lt = -1; }
                report += "\n  ・型 " + lt + " " + visibleText(textOf(left[q]));
            }
            if (left.length > 5) report += "\n  … 他 " + (left.length - 5) + " 件";
        }
        plugin.statusText = report;

        if (cfg.verbose) logRemoval(targets, removed, cfg.removeMode);
        console.log("移動ド階名: 削除 " + removed + " 件 / 対象 " + targets.length + " 件");
    }

    //===========================================================  操作 2: 付与
    // 既存テキストには一切触れない。
    function runApply() {
        if (!scoreReady()) return;

        var ctx   = beginOperation();
        var cfg   = ctx.cfg;
        var range = ctx.range;
        if (ctx.aborted) return; // 範囲取得失敗時は何もしない (#3)

        var notes     = collectNotes(cfg, range);
        var decisions = buildDecisions(cfg, range, notes);
        var res       = applySolfege(cfg, range, decisions);

        plugin.statusText = buildStatusLines(decisions, res.count, res.tiedSkips, res.keys);

        if (cfg.verbose) logDecisions(decisions);
        console.log("移動ド階名: " + res.count + " 個付与 / 区間 " + decisions.length);
    }

    //===========================================================  走査
    // 範囲内の和音を staff → voice の順に 1 回ずつ走査する。
    // カーソルの制御はこの関数だけで行う。
    function forEachChord(startTick, endTick, startStaff, endStaff, voiceCount, cb) {
        var score = curScore;
        for (var staff = startStaff; staff <= endStaff && staff < score.nstaves; staff++) {
            for (var voice = 0; voice < voiceCount; voice++) {
                var c = score.newCursor();
                c.staffIdx = staff;
                c.voice = voice;
                c.rewindToTick(startTick);
                while (c.segment && c.tick < endTick) {
                    var chord = c.element;
                    if (chord && chord.type === Element.CHORD && chord.notes && chord.notes.length > 0) {
                        cb(c, chord, staff, voice);
                    }
                    c.next();
                }
            }
        }
    }

    //===========================================================  音の収集
    // 範囲内の音符を { tick, pitch, tpc, dur } で平坦化して返す
    function collectNotes(cfg, range) {
        var streams = {};   // "staff:voice" → [{ tick, notes }]
        var order = [];
        var voiceCount = cfg.allVoices ? 4 : 1;

        forEachChord(range.startTick, range.endTick, range.startStaff, range.endStaff, voiceCount,
            function (c, chord, staff, voice) {
                var key = staff + ":" + voice;
                if (!streams[key]) { streams[key] = []; order.push(key); }
                var ns = [];
                for (var i = 0; i < chord.notes.length; i++) {
                    ns.push({ pitch: chord.notes[i].pitch, tpc: tpcOf(chord.notes[i]) });
                }
                streams[key].push({ tick: c.tick, notes: ns });
            });

        // 音長は「同じ声部の次の和音までの距離」で決める（声部をまたいで混ぜない）
        var out = [];
        for (var s = 0; s < order.length; s++) {
            var parts = order[s].split(":");
            var st = parseInt(parts[0], 10);
            var vo = parseInt(parts[1], 10);
            var evts = streams[order[s]];
            for (var k = 0; k < evts.length; k++) {
                var next = (k + 1 < evts.length) ? evts[k + 1].tick : range.endTick;
                var dur = Math.max(1, next - evts[k].tick);
                for (var j = 0; j < evts[k].notes.length; j++) {
                    out.push({
                        tick: evts[k].tick, staff: st, voice: vo,
                        pitch: evts[k].notes[j].pitch, tpc: evts[k].notes[j].tpc, dur: dur
                    });
                }
            }
        }
        return out;
    }

    // 調号が変わる位置で区切った区間リストを作る（処理範囲の先頭段・第 1 声部で走査）
    function buildRegions(score, startStaff, startTick, endTick) {
        var regions = [];
        var c = score.newCursor();
        c.staffIdx = startStaff;
        c.voice = 0;
        c.rewindToTick(startTick);

        var cur = null;
        while (c.segment && c.tick < endTick) {
            var ks = keySignatureOf(c);
            if (ks === null) ks = 0;
            if (!cur || ks !== cur.ks) {
                cur = { ks: ks, startTick: c.tick, endTick: endTick };
                regions.push(cur);
            }
            c.next();
        }
        if (regions.length === 0) {
            regions.push({ ks: 0, startTick: startTick, endTick: endTick });
        }
        for (var i = 0; i < regions.length; i++) {
            regions[i].endTick = (i + 1 < regions.length) ? regions[i + 1].startTick : endTick;
        }
        return regions;
    }

    //=======================================================  調の判定（経路探索）
    // 状態 k = 0..11 長調（主音ピッチクラス k） / 12..23 短調（主音ピッチクラス k-12）

    // 状態番号 → 候補（{mode, tonicTpc, tonicPc, fifths}）
    function candOf(k) {
        var minor = (k >= 12);
        var pc = minor ? (k - 12) : k;
        if (minor) {
            var rel = (pc + 3) % 12;              // 関係長調の主音
            var f = plugin.majorFifths[rel];
            return { mode: "minor", tonicTpc: plugin.tpcBaseNote + f + 3, tonicPc: pc, fifths: f };
        }
        var fM = plugin.majorFifths[pc];
        return { mode: "major", tonicTpc: plugin.tpcBaseNote + fM, tonicPc: pc, fifths: fM };
    }

    // 五度圏上の循環距離
    function circleDistance(a, b) {
        var d = (((a - b) % 12) + 12) % 12;
        return Math.min(d, 12 - d);
    }

    // 遷移コスト（前区間 j → 現区間 k）
    function transitionCost(j, k, strength) {
        if (j === k) return 0;
        var cj = candOf(j), ck = candOf(k);
        if (cj.tonicPc === ck.tonicPc && cj.mode !== ck.mode) {
            return plugin.transParallel * strength;      // 平行調
        }
        if (cj.fifths === ck.fifths) {
            return plugin.transRelative * strength;      // 関係調
        }
        var d = circleDistance(cj.fifths, ck.fifths);
        return Math.min(plugin.transMax, plugin.transAlpha * d) * strength;
    }

    // 調号のずれによるコスト（書かれた調号と離れた調を選ぶほど大きくなる）
    function ksPenalty(ks, k) {
        return Math.min(plugin.ksPenaltyMax, plugin.ksGamma * Math.abs(ks - candOf(k).fifths));
    }

    function logSumExp(vals) {
        var m = vals[0];
        for (var i = 1; i < vals.length; i++) if (vals[i] > m) m = vals[i];
        var sum = 0;
        for (var j = 0; j < vals.length; j++) sum += Math.exp(vals[j] - m);
        return m + Math.log(sum);
    }

    // 区間ごとの emission（24 調のスコア）と、音符の有無
    function emissionMatrix(regions, notes) {
        var E = [], empty = [], beats = [];
        for (var r = 0; r < regions.length; r++) {
            var rg = regions[r];
            var ns = [];
            for (var i = 0; i < notes.length; i++) {
                if (notes[i].tick >= rg.startTick && notes[i].tick < rg.endTick) ns.push(notes[i]);
            }
            var agg = aggregate(ns);
            var b = (rg.endTick - rg.startTick) / plugin.ticksPerBeat;
            beats.push(b);
            var w = Math.min(1, b / plugin.emitBeatUnits);
            var row = [];
            var noNotes = (agg.total <= 0);
            for (var k = 0; k < plugin.keyStates; k++) {
                row.push(noNotes ? 0 : evaluate(candOf(k), agg).score * w);
            }
            E.push(row);
            empty.push(noNotes);
        }
        return { E: E, empty: empty, beats: beats };
    }

    // Viterbi 本体。戻り値は最良経路（状態番号の配列）
    function viterbiPath(E, regions, strength) {
        var R = E.length, N = plugin.keyStates;
        var dp = [], back = [];
        for (var r = 0; r < R; r++) {
            dp.push(new Array(N));
            back.push(new Array(N));
        }
        for (var k0 = 0; k0 < N; k0++) {
            dp[0][k0] = E[0][k0] - ksPenalty(regions[0].ks, k0);
            back[0][k0] = -1;
        }
        for (var rr = 1; rr < R; rr++) {
            for (var k = 0; k < N; k++) {
                var best = -1e18, bj = 0;
                for (var j = 0; j < N; j++) {
                    var v = dp[rr - 1][j] - transitionCost(j, k, strength);
                    if (v > best) { best = v; bj = j; }
                }
                dp[rr][k] = E[rr][k] - ksPenalty(regions[rr].ks, k) + best;
                back[rr][k] = bj;
            }
        }
        var last = 0, bestLast = -1e18;
        for (var k1 = 0; k1 < N; k1++) {
            if (dp[R - 1][k1] > bestLast) { bestLast = dp[R - 1][k1]; last = k1; }
        }
        var path = [last];
        for (var r2 = R - 1; r2 > 0; r2--) {
            last = back[r2][last];
            path.push(last);
        }
        path.reverse();
        return path;
    }

    // 周辺確率（forward-backward）。各区間で 24 調の事後分布を返す
    function posteriors(E, regions, strength) {
        var R = E.length, N = plugin.keyStates;
        var A = [], B = [];
        for (var r = 0; r < R; r++) {
            A.push(new Array(N));
            B.push(new Array(N));
        }
        for (var k0 = 0; k0 < N; k0++) A[0][k0] = E[0][k0] - ksPenalty(regions[0].ks, k0);
        for (var rr = 1; rr < R; rr++) {
            for (var k = 0; k < N; k++) {
                var vals = [];
                for (var j = 0; j < N; j++) vals.push(A[rr - 1][j] - transitionCost(j, k, strength));
                A[rr][k] = E[rr][k] - ksPenalty(regions[rr].ks, k) + logSumExp(vals);
            }
        }
        for (var k2 = 0; k2 < N; k2++) B[R - 1][k2] = 0;
        for (var r3 = R - 2; r3 >= 0; r3--) {
            for (var k3 = 0; k3 < N; k3++) {
                var vs = [];
                for (var j2 = 0; j2 < N; j2++) {
                    vs.push(B[r3 + 1][j2] + E[r3 + 1][j2] - ksPenalty(regions[r3 + 1].ks, j2)
                            - transitionCost(k3, j2, strength));
                }
                B[r3][k3] = logSumExp(vs);
            }
        }
        var P = [];
        for (var r4 = 0; r4 < R; r4++) {
            var all = [];
            for (var k4 = 0; k4 < N; k4++) all.push(A[r4][k4] + B[r4][k4]);
            var z = logSumExp(all);
            var row = [];
            for (var k5 = 0; k5 < N; k5++) row.push(Math.exp(all[k5] - z));
            P.push(row);
        }
        return P;
    }

    // 経路と事後確率から decision 配列を作る
    function decisionsFromPath(regions, path, post, empty, E, beats) {
        var out = [];
        for (var r = 0; r < regions.length; r++) {
            var k = path[r];
            var c = candOf(k);
            var conf = empty[r] ? 0 : post[r][k];

            var reasons = [];
            reasons.push("第 " + (r + 1) + " 区間の候補 " + plugin.keyStates + " 調をまとめて比較");
            if (empty[r]) reasons.push("区間内に音符がないため前後の区間から継承");
            if (r > 0) {
                var prev = path[r - 1];
                reasons.push("直前の区間からの遷移コスト " +
                             transitionCost(prev, k, 1.0).toFixed(1));
            }
            reasons.push("調号 " + regions[r].ks + " とのずれコスト " +
                         ksPenalty(regions[r].ks, k).toFixed(1));
            reasons.push("証拠 " + E[r][k].toFixed(1) + " 点（" + Math.round(beats[r]) + " 拍）");

            // 上位 3 候補
            var order = [];
            for (var q = 0; q < plugin.keyStates; q++) order.push(q);
            order.sort(function (a, b) { return post[r][b] - post[r][a]; });
            var alt = [];
            for (var t = 0; t < order.length && alt.length < 3; t++) {
                if (order[t] === k) continue;
                var ac = candOf(order[t]);
                alt.push(keyName(ac.tonicTpc, ac.mode) + " " + Math.round(post[r][order[t]] * 100) + "%");
            }

            var suffix = "";
            if (empty[r]) suffix = "（音なし・継承）";

            out.push({
                tonicTpc: c.tonicTpc,
                mode: c.mode,
                confidence: conf,
                label: keyName(c.tonicTpc, c.mode) + suffix,
                reasons: reasons,
                alternates: alt,
                keyIndex: k,
                startTick: regions[r].startTick,
                endTick: regions[r].endTick
            });
        }
        return out;
    }

    // 自動判定（24 調 + Viterbi + 周辺確率）
    function autoDecisions(regions, notes, cfg) {
        var em = emissionMatrix(regions, notes);
        var strength = plugin.transitionStrength[cfg.transition];
        var path = viterbiPath(em.E, regions, strength);
        var post = posteriors(em.E, regions, strength);
        return decisionsFromPath(regions, path, post, em.empty, em.E, em.beats);
    }

    // 明示指定（調号から長調 / 短調・主音手動）は経路探索せず即決する
    function forcedDecision(region, cfg) {
        var majorTpc = plugin.tpcBaseNote + region.ks;

        if (cfg.modeIdx === plugin.keyModes.manual) {
            return {
                tonicTpc: cfg.manualTpc, mode: "manual", confidence: 1.0,
                label: "主音 " + jpNameOf(cfg.manualTpc),
                reasons: ["主音を手動指定"], alternates: []
            };
        }
        if (cfg.modeIdx === plugin.keyModes.major) {
            return {
                tonicTpc: majorTpc, mode: "major", confidence: 1.0,
                label: keyName(majorTpc, "major"),
                reasons: ["調号を長調として解釈"], alternates: []
            };
        }
        var tonicMinor = cfg.laMinor ? majorTpc : (majorTpc + 3);
        return {
            tonicTpc: tonicMinor, mode: "minor", confidence: 1.0,
            label: keyName(tonicMinor, "minor") + (cfg.laMinor ? "（ラ基準）" : ""),
            reasons: [cfg.laMinor ? "関係長調の主音を「ラ」と読む指定" : "調号を短調として解釈"],
            alternates: []
        };
    }

    // 区間内の音符を集計
    function aggregate(notes) {
        var pcDur = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0];
        var tpcDur = {};
        var total = 0;
        var byTick = {};
        var ticks = [];

        for (var i = 0; i < notes.length; i++) {
            var n = notes[i];
            var d = n.dur > 0 ? n.dur : 1;
            var pc = ((n.pitch % 12) + 12) % 12;
            pcDur[pc] += d;
            total += d;
            tpcDur[n.tpc] = (tpcDur[n.tpc] || 0) + d;
            if (!byTick[n.tick]) {
                byTick[n.tick] = [];
                ticks.push(n.tick);
            }
            byTick[n.tick].push(n);
        }
        ticks.sort(function (a, b) { return a - b; });
        return { pcDur: pcDur, tpcDur: tpcDur, total: total, byTick: byTick, ticks: ticks };
    }

    // 1 候補の調について点数を計算する（配点は scoreWeights を参照）
    function evaluate(cand, agg) {
        var w = plugin.scoreWeights;
        var ton = cand.tonicPc;
        var res = { score: 0, detail: [] };
        // 音符がない区間は呼ばれない前提だが、破綻しないよう先に返す
        if (!agg || !agg.ticks || agg.ticks.length === 0) return res;

        // --- 1. 終止のバス音 ---
        var lastNotes = agg.byTick[agg.ticks[agg.ticks.length - 1]];
        var bassPc = bassPcOf(lastNotes);
        if (bassPc === ton) {
            res.score += w.cadenceBass;
            res.detail.push("終止のバス音が主音 (+" + w.cadenceBass.toFixed(1) + ")");
        } else if (hasPc(lastNotes, ton)) {
            res.score += w.cadenceTonicInChord;
            res.detail.push("終止和音に主音を含む (+" + w.cadenceTonicInChord.toFixed(1) + ")");
        } else {
            res.detail.push("終止に主音なし (0.0)");
        }

        // --- 2. 主音上の 3 度 ---
        var dMaj3 = agg.pcDur[(ton + 4) % 12];
        var dMin3 = agg.pcDur[(ton + 3) % 12];
        var v3 = (dMaj3 - dMin3) / (dMaj3 + dMin3 + 1e-9);
        var s3 = w.thirdDegree * v3 * (cand.mode === "major" ? 1 : -1);
        res.score += s3;
        if (Math.abs(s3) >= plugin.thirdDetailMin) {
            res.detail.push((v3 > 0 ? "長 3 度が優位" : "短 3 度が優位") +
                            " (" + (s3 >= 0 ? "+" : "") + s3.toFixed(1) + ")");
        }

        // --- 3. 導音（主音の半音下、幹音としての綴り）---
        var leadTpc = cand.tonicTpc + 5;
        var dLead = agg.tpcDur[leadTpc] || 0;
        var lv = Math.min(1, dLead / (plugin.leadTimeBase * agg.total + 1));
        res.score += w.leadingTone * lv;
        if (lv >= plugin.leadDetailMin) {
            res.detail.push("導音 " + jpNameOf(leadTpc) + " が出現 (+" +
                            (w.leadingTone * lv).toFixed(1) + ")");
        }

        // --- 4. 度数のヒストグラムとの相関 ---
        var corr = profileCorr(agg.pcDur, cand.mode === "major" ? plugin.ksMajor : plugin.ksMinor, ton);
        res.score += w.profile * corr;
        res.detail.push("度数分布の相関 " + corr.toFixed(2) + " (+" + (w.profile * corr).toFixed(1) + ")");

        // --- 5. 冒頭の主音 ---
        if (hasPc(agg.byTick[agg.ticks[0]], ton)) {
            res.score += w.openingTonic;
            res.detail.push("冒頭に主音 (+" + w.openingTonic.toFixed(1) + ")");
        }

        // --- 6. V→I 終止 ---
        if (agg.ticks.length >= 2) {
            var prevNotes = agg.byTick[agg.ticks[agg.ticks.length - 2]];
            if (bassPcOf(prevNotes) === (ton + 7) % 12 && bassPc === ton) {
                res.score += w.dominantCadence;
                res.detail.push("V→I 終止 (+" + w.dominantCadence.toFixed(1) + ")");
            }
        }

        return res;
    }

    //=========================================================  小道具
    //=======================================================  既存テキストの削除
    // 予備経路: 範囲を選択し、selection.elements から譜表テキストとシステムテキストを集める
    // （removeMode: 1=階名らしいものだけ, 2=範囲内の譜表テキストすべて）
    // selectRange が要素を返さない場合があるため、主経路は collectTextsBySegment。
    function collectTextsInRange(startTick, endTick, startStaff, endStaff, removeMode) {
        var out = [];
        var sel = curScore.selection;
        var ok = false;
        try {
            ok = sel.selectRange(startTick, endTick + 1, startStaff, endStaff + 1);
        } catch (e) {
            ok = false;
        }
        plugin.diag.rangeOk = !!ok;
        if (!ok) {
            dbg("範囲選択に失敗したため、この経路では収集できません。");
            return out;
        }

        var els = sel.elements;
        plugin.diag.elemTotal = els.length;
        dbg("範囲選択の要素数 = " + els.length);
        for (var i = 0; i < els.length; i++) {
            var el = els[i];
            var t = -1;
            try { t = el.type; } catch (et) { t = -1; }
            if (t !== Element.STAFF_TEXT && t !== Element.SYSTEM_TEXT) continue;
            acceptText(el, t, removeMode, out);
        }
        try { sel.clear(); } catch (e2) {}
        return out;
    }

    // 主経路の収集: セグメントを走査してテキストを拾う。
    // 段 × 声部（0〜3）をすべて回し、セグメントの注釈に加えて要素の子も見る。
    // 休符にもテキストが付くため、和音だけを走査すると取りこぼす。
    function collectTextsBySegment(startTick, endTick, startStaff, endStaff, removeMode) {
        var out = [];
        var scanned = 0;

        for (var staff = startStaff; staff <= endStaff; staff++) {
            for (var voice = 0; voice < 4; voice++) {
                var c = curScore.newCursor();
                c.staffIdx = staff;
                c.voice = voice;
                c.rewindToTick(startTick);

                // endTick は「選択末尾のセグメントの tick」を指すことがあるため包括で見る
                while (c.segment && c.tick <= endTick) {
                    scanned++;
                    collectAtSegment(c, removeMode, out);
                    c.next();
                }
            }
        }

        dbg("セグメント走査: 走査 " + scanned + " / 候補 " + out.length + " 件");
        return out;
    }

    // 要素の実体で重複を排除して追加する。追加できたら true。
    function pushUnique(arr, el) {
        for (var i = 0; i < arr.length; i++) {
            if (arr[i] === el) return false;
        }
        arr.push(el);
        return true;
    }

    // 1 つのセグメントに付いたテキストを集める（セグメントの注釈と、要素の子の両方）
    function collectAtSegment(c, removeMode, out) {
        // (a) セグメントに直接付いた注釈
        var anns = null;
        try { anns = c.segment.annotations; } catch (e) { anns = null; }
        if (anns) {
            for (var i = 0; i < anns.length; i++) {
                var el = anns[i];
                var t = -1;
                try { t = el.type; } catch (e2) { t = -1; }
                if (t !== Element.STAFF_TEXT && t !== Element.SYSTEM_TEXT) continue;
                acceptText(el, t, removeMode, out);
            }
        }

        // (b) 音符・休符などの要素に子として付いたテキスト
        var host = null;
        try { host = c.element; } catch (eH) { host = null; }
        if (!host) return;

        var hosts = [host];
        var hn = 0;
        try { hn = host.notes ? host.notes.length : 0; } catch (eN) { hn = 0; }
        for (var q = 0; q < hn; q++) hosts.push(host.notes[q]);

        for (var h = 0; h < hosts.length; h++) {
            var kids = childElements(hosts[h]);
            for (var k = 0; k < kids.length; k++) {
                var kid = kids[k];
                var kt = -1;
                try { kt = kid.type; } catch (eK) { kt = -1; }
                if (!plugin.isTextChildType(kt)) continue;
                acceptText(kid, kt, removeMode, out);
            }
        }
    }

    // 削除対象として受け入れるか判定し、通れば実体で重複を除いて追加する。
    // (tick, 文字列) で畳むと、同じ位置に重ねて付いた複数枚のうち 1 枚しか消せない。
    function acceptText(el, type, removeMode, out) {
        plugin.diag.cand++;
        var txt = textOf(el);
        if (removeMode === 1) {
            var t = txt.replace(/^\s+|\s+$/g, "");
            // 1 文字音名（C / A / B / H など）は既定では削除しない (#2)
            if (!isSolfegeText(t) || plugin.riskySingle[t] === 1) {
                plugin.diag.excluded.push({ type: type, text: rawTextOf(el) });
                return;
            }
        }
        if (pushUnique(out, el)) plugin.diag.matched++;
    }

    // 要素から文字列を取り出す（失敗時は空文字）
    // MuseScore の Text は fontSize 等を設定すると本文をリッチテキストで保持する。
    // 例: <font size="8"/>do  このままでは階名集合との完全一致に載らないので、
    // タグを落として実文字列にしてから照合する。
    function stripMarkup(str) {
        if (!str) return "";
        var v = "" + str;
        v = v.replace(/<[^>]*>/g, "");
        v = v.replace(/&lt;/g, "<").replace(/&gt;/g, ">");
        v = v.replace(/&quot;/g, "\"").replace(/&#39;/g, "'").replace(/&amp;/g, "&");
        v = v.replace(/\u00a0/g, " ");
        return v;
    }

    // 要素の表示文字列（マークアップを除去したもの）
    function textOf(el) {
        try {
            var p = el.plainText;
            if (typeof p === "string" && p.length > 0) return stripMarkup(p);
        } catch (e0) {}
        try {
            var v = el.text;
            if (typeof v === "string" && v.length > 0) return stripMarkup(v);
        } catch (e) {}
        return "";
    }

    // 生の文字列（画面の除外一覧に出す用。何が入っていたかを見せる）
    function rawTextOf(el) {
        try {
            var v = el.text;
            if (typeof v === "string") return v;
        } catch (e) {}
        return "";
    }

    // 階名の 1 要素を判定する。変化記号を落としても集合に載るなら階名とみなす。
    // これで重変化（do♯♯ / mi♭♭ / 嬰嬰ハ）や、標準に名前のない音（do♭ / mi♯）も拾える。
    function isSolfegeWord(w) {
        var q = w.replace(/^\s+|\s+$/g, "");
        if (q.length === 0) return false;
        if (plugin.solfegeSet[q] === 1) return true;
        var n = q.replace(/^[嬰変]+/, "").replace(/[♯♭#b]+$/, "");
        if (n.length === 0 || n === q) return false;
        return plugin.solfegeSet[n] === 1;
    }

    // 階名として解釈できる文字列か（前後の空白は無視）
    function isSolfegeText(str) {
        if (!str) return false;
        var t = str.replace(/^\s+|\s+$/g, "");
        if (t.length === 0) return false;
        if (isSolfegeWord(t)) return true;
        // 和音の全構成音を 1 つにまとめた表記（例: ハ・ホ・ト）
        if (t.indexOf("・") > 0) {
            var parts = t.split("・");
            if (parts.length < 2) return false;
            for (var i = 0; i < parts.length; i++) {
                if (!isSolfegeWord(parts[i])) return false;
            }
            return true;
        }
        return false;
    }

    // 要素の子要素を安全に取り出す
    function childElements(el) {
        var out = [];
        try {
            var e = el.elements;
            if (e && e.length) out = e;
        } catch (e1) {}
        return out || [];
    }

    // 音符・和音の子として付く「テキスト系」要素かどうか。
    // FINGERING だけを見ていると、別の型で付いた階名（TEXT / STAFF_TEXT 相当）を取りこぼす。
    function isTextChildType(t) {
        if (t === Element.FINGERING) return true;
        try { if (t === Element.TEXT) return true; } catch (e1) {}
        try { if (t === Element.STAFF_TEXT) return true; } catch (e2) {}
        try { if (t === Element.SYSTEM_TEXT) return true; } catch (e3) {}
        return false;
    }

    // 1 要素を消す。removeElement を受け付けない型（音符の子など）に備え、
    // 親の remove() も試す。戻り値は「どれかが成功したか」。
    function removeOne(el) {
        try {
            removeElement(el);
            return true;
        } catch (e1) {}
        try {
            var par = el.parent;
            if (par && typeof par.remove === "function") {
                par.remove(el);
                return true;
            }
        } catch (e2) {}
        return false;
    }

    function removeElements(list) {
        if (!list || list.length === 0) return 0;
        var n = 0;
        var failed = 0;
        var firstError = "";

        curScore.startCmd();
        for (var i = 0; i < list.length; i++) {
            if (plugin.removeOne(list[i])) {
                n++;
            } else {
                failed++;
                if (failed === 1) {
                    firstError = "削除 API が受け付けませんでした";
                    plugin.diag.failedAt = i;
                    plugin.diag.failedText = textOf(list[i]);
                    try { plugin.diag.failedType = list[i].type; } catch (e3) {}
                }
            }
        }
        curScore.endCmd();

        if (failed > 0) {
            console.log("移動ド階名: 削除に失敗 " + failed + " 件（最初のエラー: " + firstError + "）");
        }
        return n;
    }

    // 削除内容をコンソールへ出力する（removeMode: 1=階名らしいもの, 2=すべて）
    function logRemoval(targets, removed, removeMode) {
        console.log("==== 移動ド階名: 既存テキストの削除（モード " + removeMode
                    + (removeMode === 2 ? "・範囲内すべて" : "・階名らしいもの") + "）====");
        console.log("対象 " + targets.length + " 件 / 削除 " + removed + " 件");
        for (var i = 0; i < targets.length && i < plugin.logListLimit; i++) {
            console.log("  ・" + textOf(targets[i]));
        }
        if (targets.length > plugin.logListLimit) {
            console.log("  … 他 " + (targets.length - plugin.logListLimit) + " 件");
        }
        console.log("=====================================");
    }

    function decisionAt(decisions, tick) {
        for (var i = 0; i < decisions.length; i++) {
            if (tick >= decisions[i].startTick && tick < decisions[i].endTick) return decisions[i];
        }
        return decisions.length > 0 ? decisions[decisions.length - 1] : null;
    }

    function logDecisions(decisions) {
        console.log("==== 移動ド階名: 調の判定 ====");
        for (var i = 0; i < decisions.length; i++) {
            var d = decisions[i];
            console.log("区間 " + (i + 1) + "（" + beatsOf(d.startTick) + " 拍〜）→ " +
                        d.label + "  確度 " + Math.round(d.confidence * 100) + "%");
            for (var j = 0; j < d.reasons.length; j++) {
                console.log("  ・" + d.reasons[j]);
            }
            if (d.alternates && d.alternates.length > 0) {
                console.log("  代替: " + d.alternates.join(" / "));
            }
        }
        console.log("==============================");
    }

    // tick を拍へ直し、小数 2 桁に丸める
    function beatsOf(tick) {
        return Math.round((tick / plugin.ticksPerBeat) * 100) / 100;
    }

    // TPC → 日本式の音名（例: 22 → 嬰ト）
    function jpNameOf(tpc) {
        var f = tpc - plugin.tpcBaseNote;
        var li = (((f * 4) % 7) + 7) % 7;
        var acc = (f - plugin.degreeFifths[li]) / 7;
        var pre = "";
        if (acc === 1) pre = "嬰";
        else if (acc === -1) pre = "変";
        else if (acc === 2) pre = "重嬰";
        else if (acc === -2) pre = "重変";
        return pre + plugin.syllables.japanese[li];
    }

    // TPC → ドイツ語の音名（調名バナー用。H 系。例: 22 → Gis）
    function germanNameOf(tpc) {
        var letters = ["C", "D", "E", "F", "G", "A", "H"];
        var f = tpc - plugin.tpcBaseNote;
        var li = (((f * 4) % 7) + 7) % 7;
        var acc = (f - plugin.degreeFifths[li]) / 7;
        var letter = letters[li];
        var suf = "";
        if (acc > 0) {
            suf = (acc === 1) ? "is" : "isis";
        } else if (acc < 0) {
            suf = (acc === -1) ? "es" : "eses";
            // ドイツ語の慣用: E♭→Es / A♭→As（Ees / Aes にしない）
            if (acc === -1 && (letter === "E" || letter === "A")) suf = "s";
            // H♭ はドイツ語で「B」（B natural は H）
            if (acc === -1 && letter === "H") { letter = "B"; suf = ""; }
        }
        return letter + suf;
    }

    // ドイツ語の調名（例: G-Dur / g-Moll）
    function germanKeyName(tpc, keyMode) {
        var n = germanNameOf(tpc);
        if (keyMode === "major") return n + "-Dur";
        return n.toLowerCase() + "-Moll";
    }

    // 五線上部に書く調名。ドイツ語表記 / 日本式表記
    function keyBannerOf(dec) {
        var isMinor = (dec.mode === "minor");
        return germanKeyName(dec.tonicTpc, isMinor ? "minor" : "major")
             + " / " + keyName(dec.tonicTpc, isMinor ? "minor" : "major");
    }

    // 調名（例: 変イ短調）
    function keyName(tpc, keyMode) {
        return jpNameOf(tpc) + (keyMode === "major" ? "長調" : "短調");
    }

    function bassPcOf(noteList) {
        var bass = noteList[0].pitch;
        for (var i = 1; i < noteList.length; i++) {
            if (noteList[i].pitch < bass) bass = noteList[i].pitch;
        }
        return ((bass % 12) + 12) % 12;
    }

    function hasPc(noteList, pc) {
        for (var i = 0; i < noteList.length; i++) {
            if (((noteList[i].pitch % 12) + 12) % 12 === pc) return true;
        }
        return false;
    }

    // 度数のヒストグラムと調プロファイルの相関係数
    function profileCorr(hist, profile, tonicPc) {
        var x = [];
        for (var i = 0; i < 12; i++) x.push(hist[(tonicPc + i) % 12]);
        return pearson(x, profile);
    }

    function pearson(a, b) {
        var n = a.length;
        var ma = 0, mb = 0;
        for (var i = 0; i < n; i++) { ma += a[i]; mb += b[i]; }
        ma /= n; mb /= n;
        var num = 0, da = 0, db = 0;
        for (var j = 0; j < n; j++) {
            var xa = a[j] - ma, xb = b[j] - mb;
            num += xa * xb; da += xa * xa; db += xb * xb;
        }
        if (da <= 0 || db <= 0) return 0;
        return num / Math.sqrt(da * db);
    }

    //=========================================================  音符処理
    // この音に付けるシラブル（TPC → 度数・変化量 → 方式別の表記）
    function syllableFor(note, tonicTpc, cfg) {
        var sol = solfegeOf(tpcOf(note), tonicTpc);
        return buildSyllable(sol.step, sol.alter, cfg.system, cfg.withAcc, cfg.accStyle);
    }

    // 和音の各音へ個別に置くモードか（全構成音かつ 2 音以上）
    function isPerNoteMode(chordMode, chord) {
        return chordMode === plugin.chordModes.all && chord.notes && chord.notes.length > 1;
    }

    // 和音の扱いに応じて、階名を付ける音符の添字を返す
    //   chordMode: 0=最高音 / 1=最低音 / 2=付けない / 3=全構成音
    function chordNoteIndices(chord, chordMode) {
        var notes = chord.notes;
        var out = [];
        if (!notes || notes.length === 0) return out;
        if (chordMode === 2) return out;
        if (chordMode === 3) {
            for (var k = 0; k < notes.length; k++) out.push(k);
            return out;
        }
        if (notes.length === 1) { out.push(0); return out; }
        var best = 0;
        for (var i = 1; i < notes.length; i++) {
            if (chordMode === 1) {
                if (notes[i].pitch < notes[best].pitch) best = i;
            } else {
                if (notes[i].pitch > notes[best].pitch) best = i;
            }
        }
        out.push(best);
        return out;
    }

    function isTied(note) {
        try {
            if (note.tieBack) return true;
        } catch (e) {}
        return false;
    }

    function tpcOf(note) {
        var t = undefined;
        try { t = note.tpc; } catch (e) { t = undefined; }
        if (typeof t === "number" && t > 0) return t;
        var pc = ((note.pitch % 12) + 12) % 12;
        var fallback = [14, 21, 16, 23, 18, 13, 20, 15, 22, 17, 24, 19];
        return fallback[pc];
    }

    function keySignatureOf(c) {
        try {
            var ks = c.keySignature;
            if (typeof ks === "number" && !isNaN(ks)) return ks;
        } catch (e) {}
        return null;
    }

    // 音符 TPC と主音 TPC から { step, alter }
    function solfegeOf(noteTpc, tonicTpc) {
        var d = noteTpc - tonicTpc;
        var step = (((d * 4) % 7) + 7) % 7;
        var naturalTpc = tonicTpc + plugin.degreeFifths[step];
        var alter = Math.round((noteTpc - naturalTpc) / 7);
        return { step: step, alter: alter };
    }

    // 松下式のシラブル。1 半音はシラブル置換、重変化は幹音＋記号。
    function matSyllable(step, alter) {
        var n = Math.abs(alter);
        var up = alter > 0;
        if (n === 1) return up ? plugin.matRaised[step] : plugin.matLowered[step];
        var marks = "";
        for (var i = 0; i < n; i++) marks += (up ? "♯" : "♭");
        return plugin.matBase[step] + marks;
    }

    function buildSyllable(step, alter, system, withAcc, accStyle) {
        // 松下式は方式そのもの、またはアメリカ式で変化音の書き方に松下式を選んだ場合に使う。
        // 幹音の綴りも揃えるため、5 度は so になる。
        var useMat = (system === "mat") || (system === "american" && accStyle === 2);
        var base = useMat ? plugin.matBase[step] : plugin.syllables[system][step];
        if (alter === 0) return base;
        // 「変化音に ♯ / ♭ を付ける」がオフなら、方式の幹音だけを返す。
        if (!withAcc) return plugin.syllables[system][step];

        var up = alter > 0;
        var n = Math.abs(alter);

        if (useMat) return matSyllable(step, alter);
        if (system === "american" && n === 1) {
            if (accStyle === 0) {
                // 拡張規則: 全 21 音にシラブルを与える
                return up ? plugin.amRaisedFull[step] : plugin.amLoweredFull[step];
            }
            var sp0 = up ? plugin.amRaised[step] : plugin.amLowered[step];
            if (sp0) return sp0;
        }
        if (system === "american" && n >= 2 && accStyle === 0) {
            // 重変化は基準シラブル＋記号 1 つ（例: di♯）
            var b2 = up ? plugin.amRaisedFull[step] : plugin.amLoweredFull[step];
            return b2 + (up ? "♯" : "♭");
        }

        if (system === "japanese") {
            var pre = up ? "嬰" : "変";
            var head = "";
            for (var i = 0; i < n; i++) head += pre;
            return head + base;
        }
        var mark = up ? "♯" : "♭";
        var tail = "";
        for (var j = 0; j < n; j++) tail += mark;
        return base + tail;
    }

    // 音符に直接付くテキスト（フィンガリング要素）として階名を置く。
    // 和音の各構成音に 1 つずつ付き、MuseScore が縦に積んで配置する。
    function addNoteText(note, text, cfg) {
        var el = null;
        try { el = newElement(Element.FINGERING); } catch (e) { return false; }
        if (!el) return false;
        try {
            el.text = text;
            try { el.placement = cfg.below ? Placement.BELOW : Placement.ABOVE; } catch (eP) {}
            try { el.fontSize = cfg.fontPt; } catch (eF) {}
            note.add(el);
            return true;
        } catch (eAdd) {
            console.log("移動ド階名: 音符付随テキストを追加できません: " + eAdd);
            return false;
        }
    }

    // その位置にある古い調名テキスト（「〜長調」「〜短調」「-Dur」「-Moll」）を消す。
    // 繰り返し実行しても重ならないようにするため。
    function removeKeyBannersAt(c) {
        var seg = null;
        try { seg = c.segment; } catch (e) { return; }
        if (!seg) return;
        var anns = null;
        try { anns = seg.annotations; } catch (e2) { return; }
        if (!anns) return;

        var victims = [];
        for (var i = 0; i < anns.length; i++) {
            var t = -1;
            try { t = anns[i].type; } catch (e3) { continue; }
            if (t !== Element.STAFF_TEXT && t !== Element.SYSTEM_TEXT) continue;
            var txt = textOf(anns[i]);
            if (txt.indexOf("長調") >= 0 || txt.indexOf("短調") >= 0
                || txt.indexOf("-Dur") >= 0 || txt.indexOf("-Moll") >= 0) {
                victims.push(anns[i]);
            }
        }
        for (var j = 0; j < victims.length; j++) {
            try { removeElement(victims[j]); } catch (e4) {}
        }
    }

    // 判定した調を、区間の先頭小節の五線上部へ書き込む
    function addKeyBanners(range, decisions) {
        var n = 0;
        for (var i = 0; i < decisions.length; i++) {
            var d = decisions[i];
            if (!d || d.tonicTpc === null || d.tonicTpc === undefined) continue;

            var c = curScore.newCursor();
            c.staffIdx = range.startStaff;
            c.voice = 0;
            c.rewindToTick(d.startTick);
            if (!c.segment) continue;

            removeKeyBannersAt(c);

            try {
                var t = newElement(Element.STAFF_TEXT);
                t.text = keyBannerOf(d);
                try { t.placement = Placement.ABOVE; } catch (eP) {}
                try { t.fontSize = 11; } catch (eF) {}
                c.add(t);
                n++;
            } catch (eAdd) {
                console.log("移動ド階名: 調名テキストを追加できません: " + eAdd);
            }
        }
        return n;
    }

    function addStaffText(c, text, cfg) {
        var t = newElement(Element.STAFF_TEXT);
        t.text = text;
        c.add(t);
        try { t.placement = cfg.below ? Placement.BELOW : Placement.ABOVE; } catch (e) {}
        try { t.fontSize = cfg.fontPt; } catch (e) {}
    }

    onRun: {
        console.log("移動ド階名: 起動");
    }
}
