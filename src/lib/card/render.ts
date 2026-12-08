// ブラウザー内でCanvasへカードを描画しPNG Blobを返す。外部通信なし（同一オリジンの静的画像のみ）。
import { CARD_HEIGHT, CARD_NOTE, CARD_WIDTH, SERVICE_NAME, TYPE_COLORS, characterImagePath, type CardModel } from "./layout";

const FONT = '"Hiragino Sans","Yu Gothic","Meiryo",sans-serif';

function loadImage(src: string): Promise<HTMLImageElement> {
  return new Promise((resolve, reject) => {
    const img = new Image();
    img.onload = () => resolve(img);
    img.onerror = () => reject(new Error("image load failed"));
    img.src = src;
  });
}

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

  ctx.fillStyle = "#fcfbf8"; // キャラクター画像の背景色に合わせる
  ctx.fillRect(0, 0, CARD_WIDTH, CARD_HEIGHT);
  ctx.fillStyle = c2.accent; // 2位は帯の補助色で表現（新規キャラクター差分は作らない）
  ctx.fillRect(0, 0, CARD_WIDTH, 24);
  ctx.fillStyle = c1.accent;
  ctx.fillRect(0, 0, CARD_WIDTH * 0.7, 24);

  ctx.textAlign = "center";
  ctx.fillStyle = "#1d2939";
  ctx.font = `700 44px ${FONT}`;
  ctx.fillText(SERVICE_NAME, CARD_WIDTH / 2, 90);

  const w = 760;
  const h = (img.height / img.width) * w;
  ctx.drawImage(img, (CARD_WIDTH - w) / 2, 120, w, h);

  const y0 = 120 + h + 20;
  ctx.fillStyle = c1.text;
  ctx.font = `800 120px ${FONT}`;
  ctx.fillText(model.code, CARD_WIDTH / 2, y0 + 100);
  ctx.fillStyle = "#1d2939";
  ctx.font = `700 36px ${FONT}`;
  ctx.fillText(`1位 ${model.primary.japanese}（${model.primary.code}）／ 2位 ${model.secondary.japanese}（${model.secondary.code}）`, CARD_WIDTH / 2, y0 + 160);
  if (model.tieInTopTwo) {
    ctx.fillStyle = "#7a4a00";
    ctx.font = `600 28px ${FONT}`;
    ctx.fillText("同点を含む順位です（固定順で表示）", CARD_WIDTH / 2, y0 + 200);
  }

  // 6タイプのスコア（小さなバーチャート）
  const top = y0 + 235;
  const rowH = 38;
  ctx.textAlign = "left";
  model.rows.forEach((r, i) => {
    const y = top + i * rowH;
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

  ctx.textAlign = "center";
  ctx.fillStyle = "#475467";
  ctx.font = `400 24px ${FONT}`;
  ctx.fillText(CARD_NOTE, CARD_WIDTH / 2, CARD_HEIGHT - 40);

  return new Promise((resolve, reject) => {
    canvas.toBlob((b) => (b ? resolve(b) : reject(new Error("toBlob failed"))), "image/png");
  });
}
