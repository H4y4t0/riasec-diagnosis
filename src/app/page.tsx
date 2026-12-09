import Link from "next/link";
import { ButtonLink, Card, Sticker, TypeBadge, typeStyle } from "../components/ui";
import { TYPE_DEFINITIONS } from "../content/types";
import styles from "./page.module.css";

export default function Home() {
  return (
    <>
      <section className={styles.hero} aria-labelledby="hero-title">
        <ul className={styles.crowd} aria-label="6体のキャラクター">
          {TYPE_DEFINITIONS.map((t) => (
            <li key={t.code}><Sticker code={t.code} /></li>
          ))}
        </ul>
        <h1 id="hero-title">RIASEC診断</h1>
        <p className={styles.lead}>
          36の質問に答えて、6つの興味の方向のうち、どれに関心が向きやすいかを振り返ります。
        </p>
        <p className={styles.facts}>36問・約5分・登録不要</p>
        <p><ButtonLink href="/diagnosis/">診断をはじめる</ButtonLink></p>
      </section>
      <section aria-labelledby="types-title">
        <h2 id="types-title">6つのタイプ</h2>
        <ul className={styles.types}>
          {TYPE_DEFINITIONS.map((t) => (
            <Card as="li" key={t.code} code={t.code} className={styles.typeCard}>
              <span style={typeStyle(t.code)} className={styles.tint}><Sticker code={t.code} /></span>
              <TypeBadge code={t.code} label={`${t.japanese}（${t.animal}）`} />
              <span>{t.keywords}</span>
            </Card>
          ))}
        </ul>
        <p><Link href="/types/">6タイプの紹介を見る</Link></p>
      </section>
      <Card as="section" className={styles.notice}>
        <h2 id="notice-title">ご利用にあたって</h2>
        <ul>
          <li>結果は自己理解の参考です。能力・適性・将来を確定するものではありません。</li>
          <li>標準化された心理検査ではありません。</li>
          <li>回答や結果はサーバーへ送信しません。詳しくは<Link href="/privacy/">プライバシー</Link>をご覧ください。</li>
        </ul>
      </Card>
      <p className={styles.note}>このサイトは開発中で、まだ公開していません。</p>
    </>
  );
}
