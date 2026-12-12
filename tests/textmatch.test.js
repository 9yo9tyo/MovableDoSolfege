// #4 テスト基盤 第 1 弾: lib/textmatch.js の回帰テスト
// 実行: node tests/textmatch.test.js
var assert = require("assert");
var tm = require("../lib/textmatch.js");

var set = tm.buildSolfegeSet();

// ---- 既存仕様の固定 ----
assert.ok(tm.isSolfegeText("ハ", set), "日本語階名");
assert.ok(tm.isSolfegeText("嬰ハ", set), "変化記号付き日本語階名");
assert.ok(tm.isSolfegeText("重変ホ", set), "重変化記号付き");
assert.ok(tm.isSolfegeText("do♯♯", set), "重嬰（アメリカ式）");
assert.ok(tm.isSolfegeText("ハ・ホ・ト", set), "和音連結表記");
assert.ok(tm.isSolfegeText("Cis", set), "独語音名（2 文字以上）");
assert.ok(tm.isSolfegeText(tm.stripMarkup('<font size="8"/>do'), set),
          "リッチテキストは stripMarkup 経由で一致");

// ---- #2 で固める新仕様: 1 文字音名と演奏指示語は既定で削除しない ----
var risky = tm.buildRiskySingle();
["C", "D", "E", "F", "G", "A", "B", "H"].forEach(function (w) {
    assert.ok(risky[w] === 1, "1 文字音名 " + w + " は riskySingle に登録される");
    assert.ok(!set[w], "1 文字音名 " + w + " は solfegeSet に含まれない");
});
assert.ok(!tm.isSolfegeText("pizz.", set), "演奏指示語は削除対象外");
assert.ok(!tm.isSolfegeText("cresc.", set), "演奏指示語は削除対象外");

// ---- stripMarkup の周辺仕様 ----
assert.strictEqual(tm.stripMarkup(""), "");
assert.strictEqual(tm.stripMarkup("&amp;"), "&");

console.log("textmatch: すべてのテストに合格しました");
