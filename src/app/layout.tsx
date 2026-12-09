import type { Metadata } from "next";
import { Noto_Sans_JP, Zen_Maru_Gothic } from "next/font/google";
import type { ReactNode } from "react";
import { Analytics } from "../components/Analytics";
import { SiteShell } from "../components/SiteShell";
import "./globals.css";

// ビルド時に取り込み、実行時に外部フォントサーバーへ通信しない（docs/18 §3.3）
const zenMaru = Zen_Maru_Gothic({ weight: ["500", "700"], preload: false, display: "swap", variable: "--font-zen-maru" });
const notoSans = Noto_Sans_JP({ weight: ["400", "500", "700"], preload: false, display: "swap", variable: "--font-noto-sans-jp" });

export const metadata: Metadata = {
  title: { default: "RIASEC診断", template: "%s | RIASEC診断" },
  description: "RIASEC診断の開発中ページです。",
  // 権利ゲート(LC-001〜LC-008)解消まで非公開。docs/15参照。
  // 全ページ共通のOGP画像1枚（結果別OGPは作らない。docs/18 §7）
  openGraph: { title: "RIASEC診断", description: "興味の傾向をのぞく自己理解の診断です。", images: [{ url: "/images/ogp.png", width: 1200, height: 630 }] },
  twitter: { card: "summary_large_image", images: ["/images/ogp.png"] },
  robots: { index: false, follow: false },
};

export default function RootLayout({ children }: { children: ReactNode }) {
  return (
    <html lang="ja" className={`${zenMaru.variable} ${notoSans.variable}`}>
      <body>
        <Analytics />
        <SiteShell>{children}</SiteShell>
      </body>
    </html>
  );
}
