#!/usr/bin/env node
// dist（単一 QML）の機械検証 (#13 フェーズ2)。
//
//   node tools/verify_dist.js
//
// 1. dist/MovableDoSolfege.qml の注入セクションを取り出し、モジュールとして読み込む
// 2. 分割版 lib/textmatch.js と同じ回帰テストを dist 側にも実行する
// 3. 分割版と dist 版の戻り値が一致することを確かめる（等価性）
//
// 失敗したら非 0 で終了する。CI で常時実行する前提。

"use strict";

const fs = require("fs");
const os = require("os");
const path = require("path");
const { execFileSync } = require("child_process");

const ROOT = path.resolve(__dirname, "..");
const DIST_QML = path.join(ROOT, "dist", "MovableDoSolfege.qml");
const LIB = path.join(ROOT, "lib", "textmatch.js");

const MARK_START = "//=== MDS-INJECT-START (lib/textmatch.js) ===";
const MARK_END = "//=== MDS-INJECT-END ===";

const EXPORTS = ["buildSolfegeSet", "buildRiskySingle", "stripMarkup",
                 "isSolfegeWord", "isSolfegeText",
                 "jpNameOf", "germanNameOf", "keyName", "germanKeyName",
                 "keyBannerTexts", "isKeyBannerText"];

function fail(msg) {
    console.error("verify_dist: " + msg);
    process.exit(1);
}

if (!fs.existsSync(DIST_QML)) fail("dist がありません。先に node tools/build_dist.js を実行してください。");

const dist = fs.readFileSync(DIST_QML, "utf8");

const startAt = dist.indexOf(MARK_START);
const endAt = dist.indexOf(MARK_END);
if (startAt < 0 || endAt < 0 || endAt < startAt) fail("注入マーカーが見つかりません");
if (dist.indexOf(MARK_START, startAt + 1) >= 0) fail("注入マーカーが複数あります");

const injected = dist.slice(dist.indexOf("\n", startAt) + 1, endAt)
    .replace(/^    /gm, "");

// 注入セクションをモジュールとして書き出す
const tmpDir = fs.mkdtempSync(path.join(os.tmpdir(), "mds-dist-"));
const tmpModule = path.join(tmpDir, "dist-textmatch.js");
fs.writeFileSync(tmpModule,
    injected + "\n\nmodule.exports = { " + EXPORTS.join(", ") + " };\n", "utf8");

// 1) 同じ回帰テストを dist 側へ
try {
    execFileSync(process.execPath, ["--test"], {
        cwd: ROOT,
        env: Object.assign({}, process.env, { TM_MODULE: tmpModule }),
        stdio: "pipe",
    });
    console.log("verify_dist: dist 版の回帰テスト 合格");
} catch (e) {
    const out = (e.stdout ? e.stdout.toString() : "") + (e.stderr ? e.stderr.toString() : "");
    console.error(out.trim());
    fail("dist 版の回帰テストが不合格");
}

// 2) 分割版との等価性
const lib = require(LIB);
const d = require(tmpModule);

const libSet = lib.buildSolfegeSet();
const distSet = d.buildSolfegeSet();
const libRisky = lib.buildRiskySingle();
const distRisky = d.buildRiskySingle();

function sameKeys(a, b) {
    const ka = Object.keys(a).sort();
    const kb = Object.keys(b).sort();
    return ka.length === kb.length && ka.every((k, i) => k === kb[i]);
}

if (!sameKeys(libSet, distSet)) fail("solfegeSet が分割版と dist 版で一致しません");
if (!sameKeys(libRisky, distRisky)) fail("riskySingle が分割版と dist 版で一致しません");
// 調名バナー（#39 / #43）: 集合そのものと判定結果を突き合わせる。
const libBanners = lib.keyBannerTexts();
const distBanners = d.keyBannerTexts();
if (!sameKeys(libBanners, distBanners)) {
    fail("keyBannerTexts が分割版と dist 版で一致しません");
}
const bannerCorpus = Object.keys(libBanners).concat([
    "A-Dur / この曲は長調", "e-Moll / サビは短調", "解説 / 主音 ハ",
    " G-Dur / ト長調 ", "G-Dur / ト長調", "G-Dur", "ここから長調", ""
]);
for (const s of bannerCorpus) {
    if (lib.isKeyBannerText(s) !== d.isKeyBannerText(s)) {
        fail("isKeyBannerText('" + s + "') が一致しません");
    }
    if (d.isKeyBannerText(s) !== (distBanners[s] === 1)) {
        fail("isKeyBannerText('" + s + "') が dist 版の集合と食い違っています");
    }
}


const corpus = [
    "ハ", "嬰ハ", "重変ホ", "do", "do♯", "do♭♭", "ハ・ホ・ト", "Cis", "Heses",
    "C", "H", "pizz.", "cresc.", "", "   ", "xyz", "ソ", "ラ♯", "mii", "ta",
    '<font size="8"/>do', "&amp;", "ド・レ・ミ",
];

for (const s of corpus) {
    const a = lib.isSolfegeText(s, libSet);
    const b = d.isSolfegeText(s, distSet);
    if (a !== b) fail("isSolfegeText('" + s + "') が一致しません（分割版 " + a + " / dist 版 " + b + "）");

    const a2 = lib.stripMarkup(s);
    const b2 = d.stripMarkup(s);
    if (a2 !== b2) fail("stripMarkup('" + s + "') が一致しません");
}

// 3) 配布物としての静的性質
// 関数名とプロパティ名の衝突（QML ではプロパティが優先され、関数呼び出しが
// TypeError になる。例: プロパティ degreeFifths と関数 degreeFifths()）。
{
    const propNames = new Set();
    const propRe = /\bproperty\s+[A-Za-z_$][\w.]*\s+([A-Za-z_$][\w$]*)\s*:/g;
    let m;
    while ((m = propRe.exec(dist))) propNames.add(m[1]);
    const fnRe = /^\s*function\s+([A-Za-z_$][\w$]*)\s*\(/gm;
    const collisions = [];
    while ((m = fnRe.exec(dist))) {
        if (propNames.has(m[1])) collisions.push(m[1]);
    }
    if (collisions.length > 0) {
        fail("関数名がプロパティ名と衝突しています: " + collisions.join(", "));
    }
}

if (/^    var [A-Za-z_$]/m.test(dist)) {
    fail("dist のオブジェクト直下に var 宣言があります（QML の読み込みに失敗します）");
}
if (/TextMatchLib/.test(dist)) fail("dist に TextMatchLib が残っています");
if (/module\.exports/.test(dist)) fail("dist に module.exports が混入しています");
if (!/readonly property bool debugMode:\s*false/.test(dist)) fail("dist の debugMode が false ではありません");

// 4) 削除経路の走査境界（#24）
// 選択範囲の endTick は排他（選択の後ろの最初のセグメントが endSegment）。
// 削除経路が付与経路と同じ「c.tick < endTick」で走査していること、
// 終端を 1 tick 広げていないことを静的に確かめる。
// QML の関数は node テストから直接呼べないため、ソースの性質として固定する。
function bodyOf(src, name) {
    const at = src.indexOf("function " + name + "(");
    if (at < 0) fail("関数 " + name + " が見つかりません");
    const open = src.indexOf("{", at);
    if (open < 0) fail("関数 " + name + " の本体が見つかりません");
    let depth = 0;
    for (let i = open; i < src.length; i++) {
        if (src[i] === "{") depth++;
        else if (src[i] === "}") {
            depth--;
            if (depth === 0) return src.slice(open, i + 1);
        }
    }
    fail("関数 " + name + " の本体を読み取れません");
}

const BOUNDARY = /while\s*\(\s*c\.segment\s*&&\s*c\.tick\s*<\s*endTick\s*\)/;
if (!BOUNDARY.test(bodyOf(dist, "forEachChord"))) {
    fail("付与経路（forEachChord）の走査境界が c.tick < endTick ではありません");
}
if (!BOUNDARY.test(bodyOf(dist, "collectTextsBySegment"))) {
    fail("削除経路（collectTextsBySegment）の走査境界が c.tick < endTick ではありません");
}
if (/c\.tick\s*<=\s*endTick/.test(dist)) {
    fail("endTick を包括で見る走査（c.tick <= endTick）が残っています");
}
if (/selectRange\s*\([^)]*endTick\s*\+\s*1/.test(bodyOf(dist, "collectTextsInRange"))) {
    fail("予備経路（collectTextsInRange）の selectRange が終端を 1 tick 広げています");
}

// 5) 調名バナーの削除条件（#26 / #32 / #34）
// 手動モードのバナーは「<ドイツ語名> / 主音 <日本語名>」で長短を含まないため、
// 「長調・短調・-Dur・-Moll」だけを消す条件では再実行時に重なる（#26）。
// 判定を部分一致や形の一致にすると、同じ位置にある利用者の譜表テキストを巻き込む（#32 / #34）。
// 生成しうる文字列の集合との完全一致に閉じていることを静的に確かめる。
const bannerText = bodyOf(dist, "isKeyBannerText");
if (/indexOf\(|\.test\(/.test(bannerText)) {
    fail("isKeyBannerText が部分一致・形の一致で判定しています（利用者のテキストを巻き込みます）");
}
if (/replace\(\/\^\\s\+/.test(bannerText) || /\btrim\(/.test(bannerText)) {
    fail("isKeyBannerText が本文を trim しています（空白付きの利用者テキストを巻き込みます）");
}
if (!/keyBannerTexts\(\)/.test(bannerText)) {
    fail("isKeyBannerText が生成集合（keyBannerTexts）との一致で判定していません");
}
const bannerSet = bodyOf(dist, "keyBannerTexts");
if (!/germanNameOf\([^)]*\)\s*\+\s*" \/ 主音 "\s*\+\s*jpNameOf\(/.test(bannerSet)) {
    fail("keyBannerTexts に手動指定のバナーが入っていません");
}
if (!/germanKeyName\([^)]*"major"\)/.test(bannerSet)) {
    fail("keyBannerTexts に自動判定（長調）のバナーが入っていません");
}
if (!/germanKeyName\([^)]*"minor"\)/.test(bannerSet)) {
    fail("keyBannerTexts に自動判定（短調）のバナーが入っていません");
}
if (!/isKeyBannerText\(/.test(bodyOf(dist, "removeKeyBannersAt"))) {
    fail("removeKeyBannersAt が isKeyBannerText を使っていません（削除条件が分散しています）");
}
if (!/" \/ "/.test(bodyOf(dist, "keyBannerOf"))) {
    fail("keyBannerOf が手動モードのバナーを「 / 」区切りで作っていません");
}
if (!/"主音 "/.test(bodyOf(dist, "forcedDecision"))) {
    fail("forcedDecision の手動モードの label が「主音 」で始まっていません");
}

fs.rmSync(tmpDir, { recursive: true, force: true });
console.log("verify_dist: 等価性チェック 合格（" + corpus.length + " 件）");
console.log("verify_dist: すべて合格");
