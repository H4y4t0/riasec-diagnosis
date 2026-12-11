// ブラウザー内でCanvasへカードを描画しPNG Blobを返す。外部通信なし（同一オリジンの静的画像のみ）。
import { CARD_HEIGHT, CARD_NOTE, CARD_WIDTH, SERVICE_NAME, TYPE_COLORS, characterImagePath, computeCardLayout, type CardModel } from "./layout";
import { HERO_SIZE, ICON_GRID, MOTIFS, heroArt } from "./heroArt";
import { TYPE_DEFINITIONS, type TypeCode } from "../../content/types";

const FONT = '"Hiragino Sans","Yu Gothic","Meiryo",sans-serif';

function loadImage(src: string): Promise<HTMLImageElement> {
  return new Promise((resolve, reject) => {
    const img = new Image();
    img.onload = () => resolve(img);
    img.onerror = () => reject(new Error("image load failed"));
    img.src = src;
  });
}

// 幅を超える文字列を1行に収める（超える場合は文字サイズを下げる）。
function fitText(ctx: CanvasRenderingContext2D, text: string, x: number, y: number, maxWidth: number, weight: number, size: number) {
  let s = size;
  ctx.font = `${weight} ${s}px ${FONT}`;
  while (ctx.measureText(text).width > maxWidth && s > 20) {
    s -= 2;
    ctx.font = `${weight} ${s}px ${FONT}`;
  }
  ctx.fillText(text, x, y);
}

// 24×24グリッドの線画アイコンを、中心(cx,cy)・一辺sizeで描く。
function drawIcon(ctx: CanvasRenderingContext2D, paths: readonly string[], cx: number, cy: number, size: number, color: string, rotateDeg = 0) {
  ctx.save();
  ctx.translate(cx, cy);
  ctx.rotate((rotateDeg * Math.PI) / 180);
  ctx.scale(size / ICON_GRID, size / ICON_GRID);
  ctx.translate(-ICON_GRID / 2, -ICON_GRID / 2);
  ctx.strokeStyle = color;
  ctx.lineWidth = 2;
  ctx.lineCap = "round";
  ctx.lineJoin = "round";
  for (const d of paths) ctx.stroke(new Path2D(d));
  ctx.restore();
}

function pill(ctx: CanvasRenderingContext2D, x: number, y: number, w: number, h: number) {
  const r = h / 2;
  ctx.beginPath();
  ctx.moveTo(x + r, y);
  ctx.arcTo(x + w, y, x + w, y + h, r);
  ctx.arcTo(x + w, y + h, x, y + h, r);
  ctx.arcTo(x, y + h, x, y, r);
  ctx.arcTo(x, y, x + w, y, r);
  ctx.closePath();
}

const tint = (c: TypeCode) => TYPE_DEFINITIONS.find((t) => t.code === c)!.color.tint;

// 共有カード（docs/18 §7、T-035）。1位=キャラクターとタイプ色、2位=動物を出さずモチーフとタイプ色。構図は結果画面と共通（heroArt.ts）。
export async function renderCardPng(model: CardModel, basePath = ""): Promise<Blob> {
  if (document.fonts?.ready) await document.fonts.ready;
  const img = await loadImage(basePath + characterImagePath(model.primary.code));
  const canvas = document.createElement("canvas");
  canvas.width = CARD_WIDTH;
  canvas.height = CARD_HEIGHT;
  const ctx = canvas.getContext("2d");
  if (!ctx) throw new Error("canvas unavailable");
  const c1 = TYPE_COLORS[model.primary.code];
  const c2 = TYPE_COLORS[model.secondary.code];
  const L = computeCardLayout({ showScores: model.showScores, tie: model.tieInTopTwo });
  const art = heroArt(model.primary.code, model.secondary.code);

  ctx.fillStyle = "#fcfbf8";
  ctx.fillRect(0, 0, CARD_WIDTH, CARD_HEIGHT);
  // 2位のタイプ色: 右下の背景装飾（文字の背後にかからない淡色）
  ctx.fillStyle = tint(model.secondary.code);
  ctx.beginPath();
  ctx.arc(CARD_WIDTH, CARD_HEIGHT, 300, 0, Math.PI * 2);
  ctx.fill();
  // 上部帯: 1位base色70%・2位base色30%
  ctx.fillStyle = c2.accent;
  ctx.fillRect(0, 0, CARD_WIDTH, L.bandHeight);
  ctx.fillStyle = c1.accent;
  ctx.fillRect(0, 0, CARD_WIDTH * 0.7, L.bandHeight);

  ctx.textAlign = "center";
  ctx.fillStyle = "#1d2939";
  ctx.font = `700 44px ${FONT}`;
  ctx.fillText(SERVICE_NAME, CARD_WIDTH / 2, 92);

  // ヒーロー: 800×800空間の構図を縮小して描く
  const k = L.hero.size / HERO_SIZE;
  ctx.save();
  ctx.translate(L.hero.x, L.hero.y);
  ctx.scale(k, k);
  for (const c of art.circles) {
    ctx.fillStyle = c.fill;
    ctx.beginPath();
    ctx.arc(c.cx, c.cy, c.r, 0, Math.PI * 2);
    ctx.fill();
  }
  ctx.fillStyle = art.ground.fill;
  ctx.beginPath();
  ctx.ellipse(art.ground.cx, art.ground.cy, art.ground.rx, art.ground.ry, 0, 0, Math.PI * 2);
  ctx.fill();
  for (const m of art.motifs) drawIcon(ctx, m.paths, m.cx, m.cy, m.size, art.secondaryColor, m.rotate);
  ctx.drawImage(img, 0, 0, HERO_SIZE, HERO_SIZE);
  ctx.restore();

  // コード: 1文字目=1位の文字色、2文字目=2位の文字色
  ctx.font = `800 120px ${FONT}`;
  const w1 = ctx.measureText(model.code[0]).width;
  const w2 = ctx.measureText(model.code[1]).width;
  const gap = 12;
  const left = (CARD_WIDTH - (w1 + gap + w2)) / 2;
  ctx.textAlign = "left";
  ctx.fillStyle = c1.text;
  ctx.fillText(model.code[0], left, L.codeY);
  ctx.fillStyle = c2.text;
  ctx.fillText(model.code[1], left + w1 + gap, L.codeY);
  ctx.textAlign = "center";

  ctx.fillStyle = "#1d2939";
  if (model.title) fitText(ctx, model.title, CARD_WIDTH / 2, L.nameY, CARD_WIDTH - 160, 700, 52);
  ctx.fillStyle = "#475467";
  if (model.tagline) fitText(ctx, model.tagline, CARD_WIDTH / 2, L.taglineY, CARD_WIDTH - 160, 400, 30);

  // 1位・2位のチップ（アイコン＋表示名＋コード）
  const chips = [
    { code: model.primary.code, text: `1位 ${model.primary.displayName}（${model.primary.code}）` },
    { code: model.secondary.code, text: `2位 ${model.secondary.displayName}（${model.secondary.code}）` },
  ];
  ctx.font = `700 28px ${FONT}`;
  const icon = 32;
  const pad = 24;
  const widths = chips.map((c) => pad + icon + 10 + ctx.measureText(c.text).width + pad);
  const chipGap = 20;
  let x = (CARD_WIDTH - (widths[0] + chipGap + widths[1])) / 2;
  chips.forEach((c, i) => {
    const col = TYPE_COLORS[c.code];
    pill(ctx, x, L.chipsY, widths[i], L.chipHeight);
    ctx.fillStyle = tint(c.code);
    ctx.fill();
    ctx.lineWidth = 3;
    ctx.strokeStyle = col.accent;
    ctx.stroke();
    drawIcon(ctx, MOTIFS[c.code].icons[0].paths, x + pad + icon / 2, L.chipsY + L.chipHeight / 2, icon, col.text);
    ctx.fillStyle = col.text;
    ctx.textAlign = "left";
    ctx.font = `700 28px ${FONT}`;
    ctx.fillText(c.text, x + pad + icon + 10, L.chipsY + L.chipHeight / 2 + 10);
    x += widths[i] + chipGap;
  });
  ctx.textAlign = "center";
  ctx.fillStyle = "#475467";
  fitText(ctx, model.motifLegend, CARD_WIDTH / 2, L.legendY, CARD_WIDTH - 160, 400, 24);

  if (model.tieInTopTwo && L.tieY !== null) {
    ctx.fillStyle = "#7a4a00";
    ctx.font = `600 26px ${FONT}`;
    ctx.fillText("同点を含む順位です（固定順で表示）", CARD_WIDTH / 2, L.tieY);
  }

  // 6タイプのスコア: 利用者が「スコアも載せる」を選んだ場合だけ描く
  if (model.showScores && L.scoresTop !== null) {
    ctx.textAlign = "left";
    model.rows.forEach((r, i) => {
      const y = L.scoresTop! + i * L.scoreRowHeight;
      ctx.fillStyle = "#1d2939";
      ctx.font = `600 24px ${FONT}`;
      ctx.fillText(`${r.code} ${r.displayName}`, 120, y + 22);
      ctx.fillStyle = "#e4e0d6";
      ctx.fillRect(360, y + 4, 480, 20);
      ctx.fillStyle = TYPE_COLORS[r.code].accent;
      ctx.fillRect(360, y + 4, (480 * r.score) / 100, 20);
      ctx.fillStyle = "#1d2939";
      ctx.textAlign = "right";
      ctx.fillText(`${Math.round(r.score)}`, 960, y + 22);
      ctx.textAlign = "left";
    });
  }

  ctx.textAlign = "center";
  ctx.fillStyle = "#475467";
  ctx.font = `400 26px ${FONT}`;
  ctx.fillText(CARD_NOTE, CARD_WIDTH / 2, L.noteY);

  return new Promise((resolve, reject) => {
    canvas.toBlob((b) => (b ? resolve(b) : reject(new Error("toBlob failed"))), "image/png");
  });
}
