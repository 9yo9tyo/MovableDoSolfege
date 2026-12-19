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
                 "isSolfegeWord", "isSolfegeText"];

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
if (/TextMatchLib/.test(dist)) fail("dist に TextMatchLib が残っています");
if (/module\.exports/.test(dist)) fail("dist に module.exports が混入しています");
if (!/readonly property bool debugMode:\s*false/.test(dist)) fail("dist の debugMode が false ではありません");

fs.rmSync(tmpDir, { recursive: true, force: true });
console.log("verify_dist: 等価性チェック 合格（" + corpus.length + " 件）");
console.log("verify_dist: すべて合格");
