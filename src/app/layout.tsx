import type { Metadata } from "next";
import type { ReactNode } from "react";
import { Analytics } from "../components/Analytics";
import { SiteShell } from "../components/SiteShell";
import "./globals.css";

export const metadata: Metadata = {
  title: { default: "RIASEC診断", template: "%s | RIASEC診断" },
  description: "RIASEC診断の開発中ページです。",
  // 権利ゲート(LC-001〜LC-008)解消まで非公開。docs/15参照。
  robots: { index: false, follow: false },
};

export default function RootLayout({ children }: { children: ReactNode }) {
  return (
    <html lang="ja">
      <body>
        <Analytics />
        <SiteShell>{children}</SiteShell>
      </body>
    </html>
  );
}
