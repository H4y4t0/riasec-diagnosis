import Link from "next/link";
import type { ReactNode } from "react";
import styles from "./SiteShell.module.css";

/** 全ページ共通の出典・非公式表示（LC-002、2026-12-10 利用者指定の文言。運営者名・M&Uは記載しない） */
export const THEORY_NOTICE =
  "本診断は、John L. Hollandが提唱したRIASEC（ホランド理論）の6つの興味領域を参考に、独自に作成した質問と結果説明を用いています。Holland本人や既存の検査機関等が監修・承認した公式診断ではありません。";

export function SiteShell({ children }: { children: ReactNode }) {
  return (
    <>
      <a className={styles.skip} href="#main">本文へ移動</a>
      <header className={styles.header}>
        <div className={styles.inner}>
          <Link href="/" className={styles.brand}>RIASEC診断</Link>
          <nav aria-label="主要ナビゲーション">
            <ul className={styles.nav}>
              <li><Link href="/types/">タイプ紹介</Link></li>
              <li><Link href="/privacy/">プライバシー</Link></li>
            </ul>
          </nav>
        </div>
      </header>
      <main id="main" className={styles.main}>{children}</main>
      <footer className={styles.footer}>
        <div className={styles.inner}>
          <nav aria-label="フッターナビゲーション">
            <ul className={styles.nav}>
              <li><Link href="/privacy/">プライバシー</Link></li>
              <li><Link href="/terms/">利用上の注意</Link></li>
            </ul>
          </nav>
          <p className={styles.small}>RIASEC診断は自己理解の参考のための興味傾向チェックです。</p>
          <p className={styles.small} data-testid="theory-notice">{THEORY_NOTICE}</p>
        </div>
      </footer>
    </>
  );
}
