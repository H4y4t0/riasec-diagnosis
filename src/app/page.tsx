import Link from "next/link";
import styles from "./page.module.css";

export default function Home() {
  return (
    <>
      <h1>RIASEC診断</h1>
      <p className={styles.lead}>
        36の質問に5段階で答えて、6つの興味の方向のうち、どれに関心が向きやすいかを振り返るための診断です。
      </p>
      <p><Link href="/diagnosis/" className={styles.cta}>診断をはじめる</Link></p>
      <p><Link href="/types/">6タイプの紹介を見る</Link></p>
      <section className={styles.notice} aria-labelledby="notice-title">
        <h2 id="notice-title">ご利用にあたって</h2>
        <ul>
          <li>結果は自己理解の参考です。能力・適性・将来を確定するものではありません。</li>
          <li>標準化された心理検査ではありません。</li>
          <li>回答や結果はサーバーへ送信しません。詳しくは<Link href="/privacy/">プライバシー</Link>をご覧ください。</li>
        </ul>
      </section>
      <p className={styles.note}>このサイトは開発中で、まだ公開していません。</p>
    </>
  );
}
