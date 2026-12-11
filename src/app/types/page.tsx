import type { Metadata } from "next";
import { Card, Sticker, TypeBadge, typeStyle } from "../../components/ui";
import { TYPE_DEFINITIONS } from "../../content/types";
import styles from "./page.module.css";

export const metadata: Metadata = { title: "6タイプ紹介" };

export default function TypesPage() {
  return (
    <>
      <h1>6タイプ紹介</h1>
      <p>
        RIASECは、興味の方向を6つに分けて整理する考え方です。ここでの説明は、回答上で関心が向きやすい方向の目安であり、人の性格や能力を分類するものではありません。順序は優劣を表しません。
      </p>
      <ul className={styles.grid}>
        {TYPE_DEFINITIONS.map((t) => (
          <Card as="li" key={t.code} code={t.code} className={styles.card}>
            <span style={typeStyle(t.code)} className={styles.tint}><Sticker code={t.code} /></span>
            <h2><TypeBadge code={t.code} label={t.displayName} /></h2>
            <p>{t.direction}ことに関心が向きやすい傾向。</p>
            <p className={styles.meta}>キーワード：{t.keywords}／理論上の分類名：{t.english}（{t.japanese}）</p>
          </Card>
        ))}
      </ul>
    </>
  );
}
