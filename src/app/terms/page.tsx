import type { Metadata } from "next";

export const metadata: Metadata = { title: "利用上の注意" };

export default function TermsPage() {
  return (
    <>
      <h1>利用上の注意</h1>
      <p>この内容は開発中の案であり、公開前に確定します。</p>
      <ul>
        <li>RIASEC診断は、ホランドのRIASEC理論を枠組みに、独自に作成した質問で興味の方向を振り返るためのものです。標準化された心理検査・妥当性が検証された尺度ではありません。</li>
        <li>結果は自己理解の参考です。職業の適性や能力、将来を確定・保証するものではありません。</li>
        <li>低い得点は、不得意や不向きを意味しません。</li>
        <li>進路や就職など重要な判断は、結果だけに頼らず、複数の情報や身近な人・専門家の意見も参考にしてください。</li>
      </ul>
    </>
  );
}
