#!/usr/bin/env node
// 配布用の単一 QML を生成する (#13 フェーズ1)。
//
//   node tools/build_dist.js
//
// 入力: MovableDoSolfege.qml + lib/textmatch.js （開発時の分割構成は変更しない）
// 出力: dist/MovableDoSolfege.qml, dist/MovableDoSolfege_v<version>.zip,
//       dist/*.sha256
//
// 失敗時は dist を一切書き換えない（サイレント生成の禁止）。決定的な出力にするため、
// zip のタイムスタンプは固定し、同一入力から 2 回ビルドすると差分ゼロになる。

"use strict";

const fs = require("fs");
const path = require("path");
const crypto = require("crypto");

const ROOT = path.resolve(process.env.MDS_ROOT || path.join(__dirname, ".."));
const SRC_QML = path.join(ROOT, "MovableDoSolfege.qml");
const SRC_LIB = path.join(ROOT, "lib", "textmatch.js");
const DIST_DIR = path.join(ROOT, "dist");
const DIST_QML = path.join(DIST_DIR, "MovableDoSolfege.qml");

const LIB_FUNCS = ["buildSolfegeSet", "buildRiskySingle", "stripMarkup",
                   "isSolfegeWord", "isSolfegeText"];
const WRAPPERS = ["stripMarkup", "isSolfegeWord", "isSolfegeText",
                  "jpNameOf", "germanNameOf", "keyName", "germanKeyName",
                  "keyBannerTexts", "isKeyBannerText"];

const MARK_START = "//=== MDS-INJECT-START (lib/textmatch.js) ===";
const MARK_END = "//=== MDS-INJECT-END ===";

function die(msg) {
    console.error("build_dist: " + msg);
    process.exit(1);
}

function sha256(text) {
    return crypto.createHash("sha256").update(text, "utf8").digest("hex");
}

function read(file) {
    if (!fs.existsSync(file)) die("入力が見つかりません: " + file);
    let text = fs.readFileSync(file, "utf8");
    // BOM を落とし、改行コードを LF に揃える。
    // Windows の Git（core.autocrlf=true）では作業コピーが CRLF になるため、
    // ここで正規化しないと下の import 行・ラッパー関数の一致判定が外れる。
    if (text.charCodeAt(0) === 0xfeff) text = text.slice(1);
    return text.replace(/\r\n?/g, "\n");
}

// lib/textmatch.js から、見出しコメントと module.exports ブロックを落とした本文を取り出す。
function libBody(lib) {
    const cut = lib.indexOf("if (typeof module !==");
    if (cut < 0) die("lib/textmatch.js に module.exports ブロックが見つかりません");
    let body = lib.slice(0, cut);

    // 先頭の連続した // 行（見出しコメント）を落とす
    const lines = body.split("\n");
    let i = 0;
    while (i < lines.length && /^\s*(\/\/.*)?$/.test(lines[i])) i++;
    body = lines.slice(i).join("\n");

    return body.replace(/\s+$/, "");
}

// QML 内の委譲ラッパー関数を関数ごと取り除く。
// 単純置換だと本文が自己再帰になるため、宣言から閉じ括弧までを丸ごと消す。
function removeWrapper(qml, name) {
    const head = "    function " + name + "(";
    const at = qml.indexOf(head);
    if (at < 0) die("委譲ラッパー " + name + " が見つかりません");
    if (qml.indexOf(head, at + 1) >= 0) die("委譲ラッパー " + name + " が複数あります");

    const close = qml.indexOf("\n    }", at);
    if (close < 0) die("委譲ラッパー " + name + " の終端が見つかりません");
    const endAt = close + "\n    }".length;

    // 直前の説明コメント（連続する // 行）も一緒に落とす
    let from = at;
    const commentBlock = qml.slice(0, at).match(/(?:[ \t]*\/\/[^\n]*\n)+$/);
    if (commentBlock) from = at - commentBlock[0].length;

    const prefix = qml.slice(0, from);
    const rest = qml.slice(endAt).replace(/^\n+/, "");
    return prefix + "\n" + rest;
}

function build() {
    const srcQml = read(SRC_QML);
    const srcLib = read(SRC_LIB);
    const libSha = sha256(srcLib);
    const qmlSha = sha256(srcQml);

    const versionMatch = srcQml.match(/^\s*version:\s*"([^"]+)"/m);
    if (!versionMatch) die("MovableDoSolfege.qml から version を取得できません");
    const version = versionMatch[1];

    let out = srcQml;

    // ① import 行を削除
    const importLine = 'import "lib/textmatch.js" as TextMatchLib\n';
    if (out.indexOf(importLine) < 0) {
        die("import 行が見つかりません（MovableDoSolfege.qml に " +
            JSON.stringify(importLine.trim()) + " があるか確認してください）");
    }
    out = out.replace(importLine, "");

    // ② 委譲ラッパー 3 本を削除
    for (const w of WRAPPERS) out = removeWrapper(out, w);

    // ③ TextMatchLib.buildXxx() の呼び出しを直接呼び出しへ
    out = out.replace(/TextMatchLib\.(buildSolfegeSet|buildRiskySingle)\(\)/g, "$1()");

    // ④ lib 本文をルートオブジェクトの末尾へ注入する
    //    先頭（MuseScore { の直後）に入れると、id: plugin より前に関数宣言が並び、
    //    4.7.8 ではダイアログが出ないまま失敗する（#13 フェーズ3 で実測）。
    //    関数宣言はオブジェクトの末尾（プロパティの後ろ）に置く。
    const body = libBody(srcLib);
    if (out.indexOf("MuseScore {") < 0) die("MuseScore { が見つかりません");
    const inject = [
        "    " + MARK_START,
        "    // 配布用の単一ファイル。lib/textmatch.js の内容をここへ結合している。",
        "    // 編集しないこと（tools/build_dist.js が生成する）。",
        body.replace(/^/gm, "    ").replace(/^\s+$/gm, "").replace(/\s+$/, ""),
        "    " + MARK_END,
        "",
    ].join("\n");
    const closeAt = out.replace(/\s+$/, "").lastIndexOf("}");
    if (closeAt < 0) die("ルートオブジェクトの閉じ括弧が見つかりません");
    out = out.slice(0, closeAt) + inject + "}\n";

    // 整形: 連続する空行を 1 行にまとめる（削除跡の空行を残さない）
    out = out.replace(/\n{3,}/g, "\n\n");

    // ⑤ debugMode を配布物では false に
    if (!/readonly property bool debugMode:\s*true/.test(out)) {
        die("debugMode: true が見つかりません");
    }
    out = out.replace(/(readonly property bool debugMode:\s*)true/, "$1false");

    // ⑥ GENERATED バナー（元ソースのハッシュを埋め込む）
    const banner = [
        "//=============================================================================",
        "// GENERATED FILE — do not edit.",
        "//",
        "// これは配布用に結合された単一ファイルです。編集は以下に対して行い、",
        "// このファイルは tools/build_dist.js で再生成してください。",
        "//   MovableDoSolfege.qml  sha256: " + qmlSha,
        "//   lib/textmatch.js      sha256: " + libSha,
        "//   version: " + version,
        "//",
        "// 生成: node tools/build_dist.js (#13)",
        "//=============================================================================",
        "",
    ].join("\n");
    out = banner + out;

    return { text: out, version, libSha, qmlSha };
}

// 生成物の静的チェック。1 つでも落ちたら dist を書かない。
function check(text) {
    const problems = [];

    if (text.indexOf("TextMatchLib") >= 0) problems.push("TextMatchLib の残骸がある");
    if (text.indexOf("module.exports") >= 0) problems.push("module.exports が混入している");
    if (!/readonly property bool debugMode:\s*false/.test(text)) {
        problems.push("debugMode が false になっていない");
    }
    if (text.split(MARK_START).length !== 2) problems.push("注入開始マーカーが 1 つでない");
    if (text.indexOf(MARK_START) < text.indexOf("id: plugin")) {
        problems.push("注入ブロックが id: plugin より前にある（読み込みに失敗する）");
    }
    if (text.split(MARK_END).length !== 2) problems.push("注入終了マーカーが 1 つでない");
    if (text.indexOf('import "lib/textmatch.js"') >= 0) problems.push("import 行が残っている");

    // 二重定義・自己再帰
    for (const name of LIB_FUNCS) {
        const defs = text.match(new RegExp("function\\s+" + name + "\\s*\\(", "g")) || [];
        if (defs.length !== 1) {
            problems.push("関数 " + name + " の定義が " + defs.length + " 個ある（1 個であるべき）");
        }
        const selfCall = new RegExp("function\\s+" + name + "\\s*\\([^)]*\\)\\s*\\{\\s*return\\s+" +
                                    name + "\\s*\\(");
        if (selfCall.test(text)) problems.push("関数 " + name + " が自己再帰になっている");
    }

    return problems;
}

// 決定的な zip を作る（タイムスタンプ・順序・パーミッションを固定）
function makeZip(fileName, content) {
    const data = Buffer.from(content, "utf8");
    const name = Buffer.from(fileName, "utf8");
    const crc = crc32(data);

    const local = Buffer.alloc(30);
    local.writeUInt32LE(0x04034b50, 0);
    local.writeUInt16LE(20, 4);            // version needed
    local.writeUInt16LE(0x0800, 6);        // UTF-8 フラグ
    local.writeUInt16LE(0, 8);             // method: store
    local.writeUInt16LE(0, 10);            // time
    local.writeUInt16LE(0x21, 12);         // date: 1980-01-01
    local.writeUInt32LE(crc, 14);
    local.writeUInt32LE(data.length, 18);
    local.writeUInt32LE(data.length, 22);
    local.writeUInt16LE(name.length, 26);
    local.writeUInt16LE(0, 28);

    const central = Buffer.alloc(46);
    central.writeUInt32LE(0x02014b50, 0);
    central.writeUInt16LE(20, 4);
    central.writeUInt16LE(20, 6);
    central.writeUInt16LE(0x0800, 8);
    central.writeUInt16LE(0, 10);
    central.writeUInt16LE(0, 12);
    central.writeUInt16LE(0x21, 14);
    central.writeUInt32LE(crc, 16);
    central.writeUInt32LE(data.length, 20);
    central.writeUInt32LE(data.length, 24);
    central.writeUInt16LE(name.length, 28);
    central.writeUInt16LE(0, 30);
    central.writeUInt16LE(0, 32);
    central.writeUInt16LE(0, 34);
    central.writeUInt16LE(0, 36);
    central.writeUInt32LE(0, 38);
    central.writeUInt32LE(0, 42);

    const end = Buffer.alloc(22);
    end.writeUInt32LE(0x06054b50, 0);
    end.writeUInt16LE(1, 8);
    end.writeUInt16LE(1, 10);
    end.writeUInt32LE(central.length + name.length, 12);
    end.writeUInt32LE(local.length + name.length + data.length, 16);

    return Buffer.concat([local, name, data, central, name, end]);
}

const CRC_TABLE = (() => {
    const table = new Int32Array(256);
    for (let n = 0; n < 256; n++) {
        let c = n;
        for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1;
        table[n] = c;
    }
    return table;
})();

function crc32(buf) {
    let c = 0xffffffff;
    for (let i = 0; i < buf.length; i++) c = CRC_TABLE[(c ^ buf[i]) & 0xff] ^ (c >>> 8);
    return (c ^ 0xffffffff) >>> 0;
}

function main() {
    const { text, version } = build();

    const problems = check(text);
    if (problems.length > 0) {
        console.error("build_dist: 静的チェックに失敗しました。dist は更新していません。");
        for (const p of problems) console.error("  - " + p);
        process.exit(1);
    }

    const zipName = "MovableDoSolfege_v" + version + ".zip";
    // 解凍したらフォルダごと Plugins へ置けるよう、zip にはフォルダを含める
    const zip = makeZip("MovableDoSolfege/MovableDoSolfege.qml", text);
    const sums = [
        sha256(text) + "  MovableDoSolfege.qml",
        crypto.createHash("sha256").update(zip).digest("hex") + "  " + zipName,
        "",
    ].join("\n");

    fs.mkdirSync(DIST_DIR, { recursive: true });
    fs.writeFileSync(DIST_QML, text, "utf8");
    fs.writeFileSync(path.join(DIST_DIR, zipName), zip);
    fs.writeFileSync(path.join(DIST_DIR, "SHA256SUMS"), sums, "utf8");

    console.log("build_dist: dist/MovableDoSolfege.qml (" + text.length + " bytes)");
    console.log("build_dist: dist/" + zipName + " (" + zip.length + " bytes)");
    console.log("build_dist: dist/SHA256SUMS");
}

main();
