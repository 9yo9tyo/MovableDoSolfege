// 調名バナーの文字列集合と判定の回帰テスト (#39)
//
// 生成しうる文字列を「期待値として固定」する。生成式の範囲や組合せが欠けても
// node --test で落ちるようにするため、集合の中身をここに書き下す。
// 期待値を生成関数から作ると、生成側の欠落をそのまま追認してしまう。

// 環境変数 TM_MODULE で対象モジュールを差し替えられる（tools/verify_dist.js が
// dist の注入セクションを指して同じテストを実行する）。

const test = require("node:test");
const assert = require("node:assert");
const path = require("path");

const lib = require(path.resolve(__dirname, process.env.TM_MODULE || "../lib/textmatch.js"));

// 調号 -7〜+7 の長調とその関係短調（+3）・ラ基準、手動指定の主音 15 通り。
// 重複を除いて 48 本。
const EXPECTED = [
    "A / 主音 イ",
    "A-Dur / イ長調",
    "As / 主音 変イ",
    "As-Dur / 変イ長調",
    "B / 主音 変ロ",
    "B-Dur / 変ロ長調",
    "C / 主音 ハ",
    "C-Dur / ハ長調",
    "Ces / 主音 変ハ",
    "Ces-Dur / 変ハ長調",
    "Cis / 主音 嬰ハ",
    "Cis-Dur / 嬰ハ長調",
    "D / 主音 ニ",
    "D-Dur / ニ長調",
    "Des / 主音 変ニ",
    "Des-Dur / 変ニ長調",
    "E / 主音 ホ",
    "E-Dur / ホ長調",
    "Es / 主音 変ホ",
    "Es-Dur / 変ホ長調",
    "F / 主音 ヘ",
    "F-Dur / ヘ長調",
    "Fis / 主音 嬰ヘ",
    "Fis-Dur / 嬰ヘ長調",
    "G / 主音 ト",
    "G-Dur / ト長調",
    "Ges / 主音 変ト",
    "Ges-Dur / 変ト長調",
    "H / 主音 ロ",
    "H-Dur / ロ長調",
    "a-Moll / イ短調",
    "ais-Moll / 嬰イ短調",
    "as-Moll / 変イ短調",
    "b-Moll / 変ロ短調",
    "c-Moll / ハ短調",
    "ces-Moll / 変ハ短調",
    "cis-Moll / 嬰ハ短調",
    "d-Moll / ニ短調",
    "des-Moll / 変ニ短調",
    "dis-Moll / 嬰ニ短調",
    "e-Moll / ホ短調",
    "es-Moll / 変ホ短調",
    "f-Moll / ヘ短調",
    "fis-Moll / 嬰ヘ短調",
    "g-Moll / ト短調",
    "ges-Moll / 変ト短調",
    "gis-Moll / 嬰ト短調",
    "h-Moll / ロ短調"
];

const TPC_BASE = 14;

test("集合は期待値 48 本と完全に一致する", () => {
    const actual = Object.keys(lib.keyBannerTexts()).sort();
    assert.deepStrictEqual(actual, EXPECTED);
});

test("調号 -7〜+7 の長調・関係短調・ラ基準がすべて入っている", () => {
    const set = lib.keyBannerTexts();
    for (let ks = -7; ks <= 7; ks++) {
        const t = TPC_BASE + ks;
        const major = lib.germanKeyName(t, "major") + " / " + lib.keyName(t, "major");
        const minor = lib.germanKeyName(t, "minor") + " / " + lib.keyName(t, "minor");
        const relMinor = lib.germanKeyName(t + 3, "minor") + " / " + lib.keyName(t + 3, "minor");
        assert.strictEqual(set[major], 1, "長調が抜けている: " + major);
        assert.strictEqual(set[minor], 1, "ラ基準の短調が抜けている: " + minor);
        assert.strictEqual(set[relMinor], 1, "関係短調が抜けている: " + relMinor);
    }
});

test("手動指定の主音 15 通りがすべて入っている", () => {
    const set = lib.keyBannerTexts();
    const tonicTpc = [14, 16, 18, 13, 15, 17, 19, 20, 21, 12, 11, 10, 9, 8, 7];
    for (const t of tonicTpc) {
        const manual = lib.germanNameOf(t) + " / 主音 " + lib.jpNameOf(t);
        assert.strictEqual(set[manual], 1, "手動指定が抜けている: " + manual);
    }
});

test("生成した文字列はすべてバナーと判定される", () => {
    for (const s of EXPECTED) {
        assert.strictEqual(lib.isKeyBannerText(s), true, "一致しない: " + s);
    }
});

test("似ているが別の文字列はバナーと判定しない", () => {
    const notBanners = [
        "A-Dur / この曲は長調",
        "e-Moll / サビは短調",
        "解説 / 主音 ハ",
        "ここから長調",
        "G-Dur",
        "ト長調",
        " G-Dur / ト長調 ",
        "G-Dur / ト長調 ",
        " G-Dur / ト長調",
        "Gis / 主音 嬰ト"
    ];
    for (const s of notBanners) {
        assert.strictEqual(lib.isKeyBannerText(s), false, "誤って一致した: " + s);
    }
});
