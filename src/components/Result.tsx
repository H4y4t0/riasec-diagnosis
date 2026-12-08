import { useState } from "react";
import { COMMON_NOTES, RESULT_CONTENT } from "../content/results";
import { TYPE_DEFINITIONS, type TypeCode } from "../content/types";
import type { DiagnosisResult } from "../lib/diagnosis/scoring";
import { trackEvent } from "../lib/analytics/events";
import { buildCardModel, cardFileName } from "../lib/card/layout";
import { renderCardPng } from "../lib/card/render";
import { CharacterImage } from "./CharacterImage";
import styles from "./Result.module.css";

const def = (c: TypeCode) => TYPE_DEFINITIONS.find((t) => t.code === c)!;

interface Props {
  result: DiagnosisResult;
  headingRef?: React.Ref<HTMLHeadingElement>;
  onRestart: () => void;
}

// 結果表示。キャラクター画像は暫定基準画像からの切り出し（権利ゲートLC-001未解消のため公開不可。ローカル/プレビュー用）。
export function Result({ result, headingRef, onRestart }: Props) {
  const content = RESULT_CONTENT[result.code];
  const first = def(result.primaryType);
  const second = def(result.secondaryType);
  const [saveError, setSaveError] = useState(false);
  async function saveCard() {
    setSaveError(false);
    try {
      const blob = await renderCardPng(buildCardModel(result));
      const url = URL.createObjectURL(blob);
      const a = document.createElement("a");
      a.href = url;
      a.download = cardFileName(result);
      a.click();
      URL.revokeObjectURL(url);
      trackEvent("card_save"); // 固定イベントのみ。コード・スコアは送らない
    } catch {
      setSaveError(true); // 失敗しても結果画面は使い続けられる
    }
  }
  return (
    <section aria-labelledby="result-title" className={styles.root}>
      <h1 id="result-title" ref={headingRef} tabIndex={-1}>あなたの興味傾向</h1>
      <CharacterImage code={result.primaryType} className={styles.character} />
      <p className={styles.code} aria-label={`診断コード ${result.code}`}>{result.code}</p>
      <p className={styles.lead}>
        1位: {first.japanese}（{first.code}・{first.animal}）／ 2位: {second.japanese}（{second.code}）
      </p>
      {result.tieInTopTwo && (
        <p role="note" className={styles.tie}>
          同点のタイプがあり、順位は固定順（R→I→A→S→E→C）で決めています。この順序に優劣の意味はありません。順位よりも「どちらにも関心がある」と読んでください。
        </p>
      )}
      {content && (
        <>
          <h2>{content.title}</h2>
          <p>{content.summary}</p>
          <h3>この結果から考えられる傾向</h3>
          <p>{content.tendency}</p>
          <h3>活動の例</h3>
          <ul>{content.activities.map((a) => <li key={a}>{a}</li>)}</ul>
          <h3>振り返りのヒント</h3>
          <p>{content.questions}</p>
        </>
      )}
      <h2>6タイプのスコア</h2>
      <ol className={styles.scores}>
        {result.ranking.map((r) => {
          const d = def(r.code);
          const value = Math.round(r.score);
          return (
            <li key={r.code}>
              <span className={styles.label}>{r.rank}位 {d.japanese}（{r.code}）{r.tied ? "（同点）" : ""}</span>
              <span className={styles.bar} aria-hidden="true">
                <span className={styles.fill} style={{ width: `${r.score}%` }} />
              </span>
              <span className={styles.value}>{value} / 100</span>
            </li>
          );
        })}
      </ol>
      <h2>ご利用にあたって</h2>
      <ul>{COMMON_NOTES.map((n) => <li key={n}>{n}</li>)}</ul>
      <p className={styles.small}>
        この診断は独自作成の簡易な質問による自己理解の参考であり、標準化された心理検査ではありません。回答と結果はこの端末のブラウザー内だけで処理され、送信・保存されません。
      </p>
      <button type="button" className={styles.restart} onClick={saveCard}>結果カードを画像で保存</button>
      {saveError && <p role="alert" className={styles.small}>画像を作成できませんでした。結果はこの画面でご確認ください。</p>}
      <button type="button" className={styles.restart} onClick={onRestart}>もう一度診断する</button>
    </section>
  );
}
