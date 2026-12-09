// ブラウザー内でCanvasへカードを描画しPNG Blobを返す。外部通信なし（同一オリジンの静的画像のみ）。
import { CARD_HEIGHT, CARD_NOTE, CARD_WIDTH, SERVICE_NAME, TYPE_COLORS, characterImagePath, computeCardLayout, type CardModel } from "./layout";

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

export async function renderCardPng(model: CardModel, basePath = ""): Promise<Blob> {
  if (document.fonts?.ready) await document.fonts.ready;
  const [img, img2] = await Promise.all([
    loadImage(basePath + characterImagePath(model.primary.code)),
    loadImage(basePath + characterImagePath(model.secondary.code)),
  ]);
  const canvas = document.createElement("canvas");
  canvas.width = CARD_WIDTH;
  canvas.height = CARD_HEIGHT;
  const ctx = canvas.getContext("2d");
  if (!ctx) throw new Error("canvas unavailable");
  const c1 = TYPE_COLORS[model.primary.code];
  const c2 = TYPE_COLORS[model.secondary.code];
  const L = computeCardLayout({ showScores: model.showScores, tie: model.tieInTopTwo, imageAspect: img.height / img.width });

  ctx.fillStyle = "#fcfbf8";
  ctx.fillRect(0, 0, CARD_WIDTH, CARD_HEIGHT);
  // 上部帯: 1位base色70%・2位base色30%（新規キャラクター差分は作らない）
  ctx.fillStyle = c2.accent;
  ctx.fillRect(0, 0, CARD_WIDTH, L.bandHeight);
  ctx.fillStyle = c1.accent;
  ctx.fillRect(0, 0, CARD_WIDTH * 0.7, L.bandHeight);

  ctx.textAlign = "center";
  ctx.fillStyle = "#1d2939";
  ctx.font = `700 44px ${FONT}`;
  ctx.fillText(SERVICE_NAME, CARD_WIDTH / 2, 92);

  const p = L.primaryImage;
  ctx.drawImage(img, p.x, p.y, p.w, p.h);

  // 2位: 右上の丸枠サブ
  const s = L.secondaryCircle;
  ctx.fillStyle = TYPE_COLORS[model.secondary.code].accent + "22";
  ctx.beginPath();
  ctx.arc(s.cx, s.cy, s.r, 0, Math.PI * 2);
  ctx.fill();
  ctx.lineWidth = 6;
  ctx.strokeStyle = c2.accent;
  ctx.stroke();
  ctx.save();
  ctx.beginPath();
  ctx.arc(s.cx, s.cy, s.r - 3, 0, Math.PI * 2);
  ctx.clip();
  const sw = s.r * 1.7;
  const sh = (img2.height / img2.width) * sw;
  ctx.drawImage(img2, s.cx - sw / 2, s.cy - sh / 2, sw, sh);
  ctx.restore();

  ctx.fillStyle = c1.text;
  ctx.font = `800 120px ${FONT}`;
  ctx.fillText(model.code, CARD_WIDTH / 2, L.codeY);
  ctx.fillStyle = "#1d2939";
  if (model.title) fitText(ctx, model.title, CARD_WIDTH / 2, L.titleY, CARD_WIDTH - 160, 700, 44);
  ctx.fillStyle = "#475467";
  if (model.tagline) fitText(ctx, model.tagline, CARD_WIDTH / 2, L.taglineY, CARD_WIDTH - 160, 400, 30);
  ctx.fillStyle = "#1d2939";
  fitText(ctx, `1位 ${model.primary.japanese}（${model.primary.code}）／ 2位 ${model.secondary.japanese}（${model.secondary.code}）`, CARD_WIDTH / 2, L.namesY, CARD_WIDTH - 160, 600, 32);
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
      ctx.fillText(`${r.code} ${r.japanese}`, 120, y + 22);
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
