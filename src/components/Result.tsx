import { useState } from "react";
import { COMBO_CONTENT, COMMON_NOTES, RESULT_CONTENT, TYPE_CONTENT } from "../content/results";
import { TYPE_DEFINITIONS, type TypeCode } from "../content/types";
import type { DiagnosisResult } from "../lib/diagnosis/scoring";
import { trackEvent } from "../lib/analytics/events";
import { SHARE_TEXT, buildCardModel, cardFileName, shareUrl } from "../lib/card/layout";
import { renderCardPng } from "../lib/card/render";
import { Button, Card, ScoreBar, Sticker, typeStyle } from "./ui";
import styles from "./Result.module.css";

const def = (c: TypeCode) => TYPE_DEFINITIONS.find((t) => t.code === c)!;
const List = ({ items }: { items: readonly string[] }) => <ul className={styles.list}>{items.map((i) => <li key={i}>{i}</li>)}</ul>;
// 問いは「。」区切りで複数の文からなるため、1問ずつの箇条書きにする。
const splitQuestions = (q: string) => q.split(/(?<=。)/).map((s) => s.trim()).filter(Boolean);

interface Props {
  result: DiagnosisResult;
  headingRef?: React.Ref<HTMLHeadingElement>;
  onRestart: () => void;
}

// 結果表示（docs/18 §6.1）。キャラクター画像は暫定基準画像（権利ゲートLC-006未解消のため公開不可。ローカル/プレビュー用）。
export function Result({ result, headingRef, onRestart }: Props) {
  const legacy = RESULT_CONTENT[result.code];
  const combo = COMBO_CONTENT[result.code];
  const type = TYPE_CONTENT[result.primaryType];
  const first = def(result.primaryType);
  const second = def(result.secondaryType);
  const [saveError, setSaveError] = useState(false);
  const [showScores, setShowScores] = useState(false); // スコアは既定で共有カードに載せない
  const canShareFiles = typeof navigator !== "undefined" && typeof navigator.canShare === "function";
  async function makeCard() {
    setSaveError(false);
    try {
      return await renderCardPng(buildCardModel(result, showScores));
    } catch {
      setSaveError(true); // 失敗しても結果画面は使い続けられる
      return null;
    }
  }
  async function saveCard() {
    const blob = await makeCard();
    if (!blob) return;
    const url = URL.createObjectURL(blob);
    const a = document.createElement("a");
    a.href = url;
    a.download = cardFileName(result);
    a.click();
    setTimeout(() => URL.revokeObjectURL(url), 1000); // クリック処理の完了後に解放
    trackEvent("card_save"); // 固定イベントのみ。コード・スコアは送らない
  }
  // Web Share APIは利用者の操作でのみ実行する。キャンセル（AbortError）はエラー扱いにしない。
  async function shareCard() {
    const blob = await makeCard();
    if (!blob) return;
    const file = new File([blob], cardFileName(result), { type: "image/png" });
    if (!navigator.canShare?.({ files: [file] })) {
      setSaveError(true);
      return;
    }
    try {
      await navigator.share({ files: [file], text: SHARE_TEXT, url: shareUrl(window.location.origin) });
    } catch (e) {
      if (!(e instanceof DOMException && e.name === "AbortError")) setSaveError(true);
    }
  }
  // X・LINEへはトップページURLと固定文だけを渡す。結果コード・スコアは含めない。
  const topUrl = typeof window === "undefined" ? "" : shareUrl(window.location.origin);
  const xHref = `https://twitter.com/intent/tweet?text=${encodeURIComponent(SHARE_TEXT)}&url=${encodeURIComponent(topUrl)}`;
  const lineHref = `https://social-plugins.line.me/lineit/share?url=${encodeURIComponent(topUrl)}`;
  return (
    <section aria-labelledby="result-title" className={styles.root}>
      <Card as="div" code={result.primaryType} className={styles.hero}>
        <h1 id="result-title" ref={headingRef} tabIndex={-1} className={styles.eyebrow}>あなたの興味傾向</h1>
        <div className={styles.heroImages}>
          <Sticker code={result.primaryType} className={styles.main} />
          <Sticker code={result.secondaryType} className={styles.sub} />
        </div>
        <p className={styles.code} aria-label={`診断コード ${result.code}`}>{result.code}</p>
        {legacy && <p className={styles.title}>{legacy.title}</p>}
        {combo && <p className={styles.tagline}>{combo.tagline}</p>}
        <p className={styles.lead}>
          1位: {first.japanese}（{first.code}・{first.animal}）／ 2位: {second.japanese}（{second.code}）
        </p>
      </Card>
      {result.tieInTopTwo && (
        <p role="note" className={styles.tie}>
          同点のタイプがあり、順位は固定順（R→I→A→S→E→C）で決めています。この順序に優劣の意味はありません。順位よりも「どちらにも関心がある」と読んでください。
        </p>
      )}
      {combo && legacy && (
        <>
          <h2>あなたの組み合わせ</h2>
          <p>{combo.body}</p>
          <h3>こんなことありませんか</h3>
          <List items={combo.examples} />
          <details className={styles.more}>
            <summary>続きを読む（特徴・強み・環境・問い）</summary>
            {type && (
              <>
                <h2>特徴と価値観</h2>
                <h3>{first.japanese}（{first.code}）の特徴</h3>
                <List items={type.features} />
                <h3>大切にしやすい価値観</h3>
                <List items={type.values} />
                <h2>強みとその活かし方</h2>
                <p>{type.strength}</p>
                <p>{combo.secondStrength}</p>
                <h2>ストレスを感じやすい環境</h2>
                <p>{type.stress}</p>
              </>
            )}
            <h2>相性のよい働き方・環境</h2>
            <List items={combo.environments} />
            <h2>キャリアのヒント</h2>
            <List items={combo.careerHints} />
            <h2>自己理解を深める問い</h2>
            <List items={splitQuestions(legacy.questions)} />
          </details>
        </>
      )}
      <h2>6タイプのスコア</h2>
      <ol className={styles.scores}>
        {result.ranking.map((r) => (
          <li key={r.code} style={typeStyle(r.code)}>
            <ScoreBar code={r.code} score={r.score} tied={r.tied} label={`${r.rank}位 ${def(r.code).japanese}（${r.code}）`} />
          </li>
        ))}
      </ol>
      <h2>ご利用にあたって</h2>
      <ul>{COMMON_NOTES.map((n) => <li key={n}>{n}</li>)}</ul>
      <p className={styles.small}>
        この診断は独自作成の簡易な質問による自己理解の参考であり、標準化された心理検査ではありません。回答と結果はこの端末のブラウザー内だけで処理され、送信・保存されません。
      </p>
      <h2>結果カードを共有する</h2>
      <label className={styles.small}>
        <input type="checkbox" checked={showScores} onChange={(e) => setShowScores(e.target.checked)} /> 6タイプのスコアもカードに載せる（既定は載せません）
      </label>
      <div className={styles.actions}>
        <Button onClick={saveCard}>画像を保存</Button>
        {canShareFiles && <Button variant="secondary" onClick={shareCard}>共有</Button>}
        <Button variant="secondary" onClick={onRestart}>もう一度診断する</Button>
      </div>
      <p className={styles.small}>
        テキスト共有（トップページのURLだけを渡します）:{" "}
        <a href={xHref} target="_blank" rel="noopener noreferrer">Xで共有</a>{" / "}
        <a href={lineHref} target="_blank" rel="noopener noreferrer">LINEで共有</a>
      </p>
      {saveError && <p role="alert" className={styles.small}>画像を作成・共有できませんでした。結果はこの画面でご確認ください。</p>}
    </section>
  );
}
