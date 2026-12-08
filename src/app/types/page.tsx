import type { Metadata } from "next";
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
          <li key={t.code} className={styles.card}>
            <h2>
              <span className={styles.code}>{t.code}</span>
              {t.japanese}（{t.english}）
            </h2>
            <p>{t.direction}ことに関心が向きやすい傾向。</p>
            <p className={styles.meta}>キーワード：{t.keywords}／キャラクター：{t.animal}</p>
          </li>
        ))}
      </ul>
    </>
  );
}
