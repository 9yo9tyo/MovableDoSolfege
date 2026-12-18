// #4 テスト基盤: lib/textmatch.js（配布物では結合後の本文）の回帰テスト
//
//   node --test
//
// 環境変数 TM_MODULE で対象モジュールを差し替えられる（tools/verify_dist.js が
// dist の注入セクションを指して同じテストを実行する）。

"use strict";

const test = require("node:test");
const assert = require("node:assert");
const path = require("path");

const modulePath = path.resolve(__dirname, process.env.TM_MODULE || "../lib/textmatch.js");
const tm = require(modulePath);

const set = tm.buildSolfegeSet();
const risky = tm.buildRiskySingle();

test("階名とみなす文字列", () => {
    const cases = [
        ["ハ", "日本語の階名"],
        ["嬰ハ", "変化記号つき日本語の階名"],
        ["重変ホ", "重変化記号つき"],
        ["do♯♯", "重嬰（アメリカ式）"],
        ["ハ・ホ・ト", "和音の連結表記"],
        ["Cis", "独語音名（2 文字以上）"],
        ["  do  ", "前後の空白は無視する"],
    ];
    for (const [text, label] of cases) {
        assert.ok(tm.isSolfegeText(text, set), label + ": " + text);
    }
});

test("階名とみなさない文字列", () => {
    const cases = [
        ["pizz.", "演奏指示語"],
        ["cresc.", "演奏指示語"],
        ["", "空文字"],
        ["   ", "空白のみ"],
        ["C", "1 文字音名は既定では対象外（riskySingle 側）"],
        ["H", "1 文字音名は既定では対象外（riskySingle 側）"],
    ];
    for (const [text, label] of cases) {
        assert.ok(!tm.isSolfegeText(text, set), label + ": '" + text + "'");
    }
});

test("1 文字音名は riskySingle に分離されている", () => {
    for (const w of ["C", "D", "E", "F", "G", "A", "B", "H"]) {
        assert.strictEqual(risky[w], 1, w + " は riskySingle に登録される");
        assert.ok(!set[w], w + " は solfegeSet に含まれない");
    }
});

test("stripMarkup はリッチテキストを実文字列へ戻す", () => {
    assert.strictEqual(tm.stripMarkup(""), "");
    assert.strictEqual(tm.stripMarkup("&amp;"), "&");
    assert.ok(tm.isSolfegeText(tm.stripMarkup('<font size="8"/>do'), set),
              "タグつきの階名も照合できる");
});

test("変化記号を落としても集合に載る語は階名とみなす", () => {
    assert.ok(tm.isSolfegeWord("do♯", set));
    assert.ok(tm.isSolfegeWord("嬰ハ", set));
    assert.ok(!tm.isSolfegeWord("xyz", set));
});
