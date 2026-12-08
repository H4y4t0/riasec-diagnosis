import Link from "next/link";
import type { ReactNode } from "react";
import styles from "./SiteShell.module.css";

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
        </div>
      </footer>
    </>
  );
}
