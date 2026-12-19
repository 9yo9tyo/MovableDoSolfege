// ビルドスクリプトの回帰テスト。
//   node --test
//
// Windows の Git（core.autocrlf=true）では作業コピーが CRLF になる。
// その状態でもビルドが通ることを固定する（Issue #13 のフェーズ3で実際に踏んだ不具合）。

"use strict";

const test = require("node:test");
const assert = require("node:assert");
const fs = require("node:fs");
const os = require("node:os");
const path = require("node:path");
const { execFileSync } = require("node:child_process");

const ROOT = path.resolve(__dirname, "..");
const SOURCES = ["MovableDoSolfege.qml", "lib/textmatch.js"];

function makeTree(eol) {
    const dir = fs.mkdtempSync(path.join(os.tmpdir(), "mds-build-"));
    fs.mkdirSync(path.join(dir, "lib"), { recursive: true });
    for (const rel of SOURCES) {
        const text = fs.readFileSync(path.join(ROOT, rel), "utf8").replace(/\r\n?/g, eol);
        fs.writeFileSync(path.join(dir, rel), text, "utf8");
    }
    return dir;
}

function build(dir) {
    execFileSync(process.execPath, [path.join(ROOT, "tools", "build_dist.js")], {
        env: Object.assign({}, process.env, { MDS_ROOT: dir }),
        stdio: "pipe",
    });
    return fs.readFileSync(path.join(dir, "dist", "MovableDoSolfege.qml"), "utf8");
}

test("LF のソースからビルドできる", () => {
    const out = build(makeTree("\n"));
    assert.match(out, /MDS-INJECT-START/);
    assert.match(out, /readonly property bool debugMode:\s*false/);
    assert.ok(!out.includes("TextMatchLib"), "TextMatchLib の残骸がない");
});

test("CRLF のソース（Windows の作業コピー）でもビルドできる", () => {
    const out = build(makeTree("\r\n"));
    assert.match(out, /MDS-INJECT-START/);
    assert.ok(!out.includes("\r"), "生成物の改行は LF に揃う");
    assert.ok(!out.includes("TextMatchLib"))
});

test("注入ブロックは id: plugin より後ろにある（先頭注入は読み込み失敗する）", () => {
    const out = build(makeTree("\n"));
    const idAt = out.indexOf("id: plugin");
    const markAt = out.indexOf("MDS-INJECT-START");
    assert.ok(idAt >= 0 && markAt > idAt, "注入はルートオブジェクトの末尾に置く");
});

test("出力は入力の改行コードに依存しない（LF と CRLF が同一結果）", () => {
    const lf = build(makeTree("\n"));
    const crlf = build(makeTree("\r\n"));
    assert.strictEqual(crlf, lf);
});

// 配布版の削除が効くこと（#13 回帰）。
// dist では委譲ラッパーを消すため、呼び出し側は set を渡さない 1 引数になる。
// 注入した判定関数が 1 引数で動かないと、「階名らしいテキスト」の削除が
// 例外で止まり、何も消えない（v4.8 で発生）。
test("注入した判定関数は 1 引数呼び出しでも動く", () => {
    const out = build(makeTree("\n"));
    const start = out.indexOf("//=== MDS-INJECT-START");
    const end = out.indexOf("//=== MDS-INJECT-END");
    assert.ok(start >= 0 && end > start, "注入ブロックがある");

    const body = out.slice(start, end);
    const fn = new Function(body + "\nreturn { buildSolfegeSet, isSolfegeWord, isSolfegeText, stripMarkup };");
    const lib = fn();

    // 呼び出し側（MovableDoSolfege.qml からラッパーを除いたもの）と同じ形
    assert.strictEqual(lib.isSolfegeText("do"), true);
    assert.strictEqual(lib.isSolfegeText(" 嬰ヘ "), true);
    assert.strictEqual(lib.isSolfegeText("ハ・ホ・ト"), true);
    assert.strictEqual(lib.isSolfegeText("pizz."), false);
    assert.strictEqual(lib.isSolfegeWord("変ロ"), true);
    assert.strictEqual(lib.stripMarkup('<font size="8"/>do'), "do");
    assert.strictEqual(lib.isSolfegeText(lib.stripMarkup('<font size="8"/>do')), true);
});
