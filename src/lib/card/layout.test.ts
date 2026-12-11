import { describe, expect, it } from "vitest";
import { QUESTIONS } from "../../content/questions";
import { diagnose } from "../diagnosis/scoring";
import { CARD_HEIGHT, CARD_WIDTH, buildCardModel, cardFileName, characterImagePath } from "./layout";
import { existsSync } from "node:fs";

function result(values: Record<string, number>) {
  const o = diagnose(QUESTIONS, Object.fromEntries(QUESTIONS.map((q) => [q.id, values[q.typeCode] ?? 3])));
  if (!o.ok) throw new Error("fail");
  return o.result;
}

describe("card layout", () => {
  it("サイズは1080x1350", () => {
    expect([CARD_WIDTH, CARD_HEIGHT]).toEqual([1080, 1350]);
  });
  it("モデルは1位・2位・6行のみで個人情報や回答を含まない", () => {
    const m = buildCardModel(result({ A: 5, S: 4 }));
    expect(m.code).toBe("AS");
    expect(m.rows).toHaveLength(6);
    expect(Object.keys(m).sort()).toEqual(["code", "motifLegend", "primary", "rows", "secondary", "showScores", "tagline", "tieInTopTwo", "title"]);
    expect(cardFileName(result({ A: 5, S: 4 }))).toBe("riasec-result-AS.png");
  });
  it("6体すべての個別素材が存在する", () => {
    for (const c of ["R", "I", "A", "S", "E", "C"] as const) {
      expect(existsSync(`public${characterImagePath(c)}`)).toBe(true);
    }
  });
});

import { CARD_BOTTOM_MARGIN, computeCardLayout, shareUrl } from "./layout";

describe("card layout geometry (docs/18 §7)", () => {
  it.each([false, true])("下端に最低48pxの余白を残し、要素が重ならない（showScores=%s、同点あり/なし）", (showScores) => {
    for (const tie of [false, true]) {
      const L = computeCardLayout({ showScores, tie });
      expect(L.contentBottom).toBeLessThanOrEqual(L.noteY - 30);
      expect(L.noteY).toBeLessThanOrEqual(CARD_HEIGHT - CARD_BOTTOM_MARGIN);
      expect(L.scoresTop === null).toBe(!showScores);
      // ヒーロー構図（背景円・影）の下端より下にコードの上端（120pxの字のおよそ92px上）を置く
      for (const [p, q] of [["R", "I"], ["C", "E"]] as const) {
        const art = heroArt(p, q);
        const artBottom = Math.max(...art.circles.map((c) => c.cy + c.r), art.ground.cy + art.ground.ry);
        expect(L.codeY - 92).toBeGreaterThan(L.hero.y + (L.hero.size * artBottom) / HERO_SIZE);
      }
      expect(L.hero.x).toBeGreaterThanOrEqual(0);
      expect(L.hero.x + L.hero.size).toBeLessThanOrEqual(CARD_WIDTH);
      const order = [L.codeY, L.nameY, L.taglineY, L.chipsY, L.chipsY + L.chipHeight, L.legendY, ...(L.tieY ? [L.tieY] : []), ...(L.scoresTop ? [L.scoresTop] : [])];
      for (let i = 1; i < order.length; i++) expect(order[i], `row ${i}`).toBeGreaterThan(order[i - 1]);
    }
  });
  it("スコアは既定で載せない", () => {
    expect(buildCardModel(result({ A: 5, S: 4 })).showScores).toBe(false);
    expect(buildCardModel(result({ A: 5, S: 4 }), true).showScores).toBe(true);
  });
  it("モデルに結果名・ひと言が入る", () => {
    const m = buildCardModel(result({ A: 5, S: 4 }));
    expect(m.title.length).toBeGreaterThan(0);
    expect(m.tagline.length).toBeGreaterThan(0);
  });
  it("共有URLはトップページのみで結果コード・スコアを含まない", () => {
    expect(shareUrl("https://example.test")).toBe("https://example.test/");
    expect(shareUrl("https://example.test")).not.toMatch(/[?#]/);
  });
});

import { readFileSync } from "node:fs";
import { HERO_SIZE, MOTIFS, MOTIF_SLOTS, heroArt } from "./heroArt";
import { TYPE_DEFINITIONS, comboName } from "../../content/types";

describe("結果ヒーロー・カードの1位/2位表現（docs/18 §6.3、T-035）", () => {
  const codes = TYPE_DEFINITIONS.map((t) => t.code);
  const pairs = codes.flatMap((a) => codes.filter((b) => b !== a).map((b) => [a, b] as const));

  it("6タイプそれぞれに独自の2位モチーフ（3アイコン）がある", () => {
    for (const c of codes) expect(MOTIFS[c].icons, c).toHaveLength(3);
    const labels = codes.map((c) => MOTIFS[c].label);
    expect(new Set(labels).size).toBe(6);
  });

  it("2位モチーフは6体どのキャラクターの切り出し範囲とも重ならない", () => {
    // 表示用PNGと同じ配置（scripts/extract_characters.mjs: 横中央・足元=600）で切り出しの外接矩形を求める
    for (const c of codes) {
      const buf = readFileSync(`assets/characters/source/${c}/riasec-${c.toLowerCase()}-cutout.png`);
      const w = buf.readUInt32BE(16);
      const h = buf.readUInt32BE(20);
      const box = { x0: Math.round((HERO_SIZE - w) / 2), x1: Math.round((HERO_SIZE - w) / 2) + w, y0: 600 - h, y1: 600 };
      for (const s of MOTIF_SLOTS) {
        // 回転しても収まる外接半径（一辺×√2/2）で判定する
        const r = (s.size * Math.SQRT2) / 2;
        const overlaps = s.cx + r > box.x0 && s.cx - r < box.x1 && s.cy + r > box.y0 && s.cy - r < box.y1;
        expect(overlaps, `${c} slot ${s.cx},${s.cy}`).toBe(false);
        expect(s.cx - r).toBeGreaterThanOrEqual(0);
        expect(s.cx + r).toBeLessThanOrEqual(HERO_SIZE);
      }
    }
  });

  it.each(pairs)("%s%s: 2位は動物ではなくモチーフとタイプ色で表し、凡例で2位のタイプを示す", (a, b) => {
    const art = heroArt(a, b);
    const second = TYPE_DEFINITIONS.find((t) => t.code === b)!;
    const first = TYPE_DEFINITIONS.find((t) => t.code === a)!;
    expect(art.secondaryColor).toBe(second.color.base);
    expect(art.primaryColor).toBe(first.color.base);
    const iconNames = MOTIFS[b].icons.map((i) => i.name);
    for (const m of art.motifs) expect(iconNames).toContain(m.name);
    expect(art.secondaryLabel).toContain(`2位の${second.displayName}（${b}）`);
    expect(MOTIFS[b].label.split("・")).not.toContain(second.animal);
    for (const t of TYPE_DEFINITIONS) expect(art.secondaryLabel).not.toContain(`${t.animal}の`);
    const m = buildCardModel(result({ [a]: 5, [b]: 4 }));
    expect(m.code).toBe(a + b);
    expect(m.title).toBe(comboName(a + b));
    expect(m.motifLegend).toBe(art.secondaryLabel);
    // 1行に収まる長さ（チップ2つ: 28pxの全角約1文字=28px、アイコン・余白込み）
    const chipW = (t: string) => 24 + 32 + 10 + t.length * 28 + 24;
    expect(chipW(`1位 ${m.primary.displayName}（${a}）`) + 20 + chipW(`2位 ${m.secondary.displayName}（${b}）`)).toBeLessThanOrEqual(CARD_WIDTH - 80);
  });
});
