// 質問定義。正本: docs/14_question_bank.md（QBank-0.1・レビュー待ち）。質問文を変更する場合は正本を先に更新する。
import type { TypeCode } from "./types";

export interface Question {
  id: string;
  order: number;
  typeCode: TypeCode;
  text: string;
}

export const QUESTION_BANK_VERSION = "QBank-0.1";

export const QUESTIONS: readonly Question[] = [
  { id: "Q-I-01", order: 1, typeCode: "I", text: "身近な出来事が起きる原因や仕組みを詳しく調べる" },
  { id: "Q-S-01", order: 2, typeCode: "S", text: "相手の話を聞き、悩みや考えを整理する手助けをする" },
  { id: "Q-R-01", order: 3, typeCode: "R", text: "工具や道具を使って、身近なものを組み立てる" },
  { id: "Q-A-01", order: 4, typeCode: "A", text: "絵やイラストを使って、自分の発想を表現する" },
  { id: "Q-C-01", order: 5, typeCode: "C", text: "書類や情報を分類し、必要なものを見つけやすく整理する" },
  { id: "Q-E-01", order: 6, typeCode: "E", text: "自分がよいと思う企画を説明し、周囲から賛同や協力を集める" },
  { id: "Q-A-02", order: 7, typeCode: "A", text: "文章や物語を通じて、自分の考えや世界観を形にする" },
  { id: "Q-R-02", order: 8, typeCode: "R", text: "動かなくなった機械や道具が、なぜ動かないのかを調べて直す" },
  { id: "Q-E-02", order: 9, typeCode: "E", text: "グループの目標や役割分担を決め、メンバーをまとめる" },
  { id: "Q-I-02", order: 10, typeCode: "I", text: "複数の資料や数字を比べ、共通点や傾向を見つける" },
  { id: "Q-S-02", order: 11, typeCode: "S", text: "誰かに分かりやすく説明し、新しいことを学ぶ手助けをする" },
  { id: "Q-C-02", order: 12, typeCode: "C", text: "数字や記録を、決められた形式に沿って正確に入力する" },
  { id: "Q-R-03", order: 13, typeCode: "R", text: "木材・金属・布などの材料を加工して、形のあるものを作る" },
  { id: "Q-A-03", order: 14, typeCode: "A", text: "音楽や音を使って、雰囲気や感情を表現する" },
  { id: "Q-S-03", order: 15, typeCode: "S", text: "グループ活動で、メンバーが協力しやすいように支える" },
  { id: "Q-E-03", order: 16, typeCode: "E", text: "イベントやプロジェクトを企画し、実現までの段取りを進める" },
  { id: "Q-C-03", order: 17, typeCode: "C", text: "決められた手順やルールに沿って、順番どおりに作業を進める" },
  { id: "Q-I-03", order: 18, typeCode: "I", text: "すぐに答えが分からない問題について、筋道を立てて考える" },
  { id: "Q-S-04", order: 19, typeCode: "S", text: "困っている人に気づき、必要な手助けをする" },
  { id: "Q-E-04", order: 20, typeCode: "E", text: "商品や活動の魅力を人前で伝え、参加・利用する人を増やす" },
  { id: "Q-I-04", order: 21, typeCode: "I", text: "実験や試し方を工夫して、自分の予想が正しいか確かめる" },
  { id: "Q-C-04", order: 22, typeCode: "C", text: "予定や締切を一覧にまとめ、進み具合を管理する" },
  { id: "Q-A-04", order: 23, typeCode: "A", text: "見た目や使いやすさに工夫を加え、新しいデザインを考える" },
  { id: "Q-R-04", order: 24, typeCode: "R", text: "機械や設備を操作して、目的に合った動きを実現する" },
  { id: "Q-E-05", order: 25, typeCode: "E", text: "複数の案を比べ、責任を持って進め方を決める" },
  { id: "Q-C-05", order: 26, typeCode: "C", text: "データや資料に間違いや抜けがないか、一つずつ確認する" },
  { id: "Q-A-05", order: 27, typeCode: "A", text: "決まった手本にとらわれず、自分なりの方法で作品を作る" },
  { id: "Q-R-05", order: 28, typeCode: "R", text: "屋外で植物を育て、成長の様子を見守る" },
  { id: "Q-I-05", order: 29, typeCode: "I", text: "科学や技術などのテーマについて、本や記事を読んで理解を深める" },
  { id: "Q-S-05", order: 30, typeCode: "S", text: "意見が異なる人たちの話を聞き、互いに理解できるように調整する" },
  { id: "Q-C-06", order: 31, typeCode: "C", text: "物品や資料の数・出入りを記録し、在庫や保管状況を整える" },
  { id: "Q-I-06", order: 32, typeCode: "I", text: "複雑な仕組みをいくつかの部分に分け、それぞれの関係を考える" },
  { id: "Q-E-06", order: 33, typeCode: "E", text: "新しい活動に必要な人・予算・協力先を集める" },
  { id: "Q-S-06", order: 34, typeCode: "S", text: "初めて参加する人が活動に加わりやすいように案内や支援をする" },
  { id: "Q-R-06", order: 35, typeCode: "R", text: "動物の世話をして、食事や生活する場所を整える" },
  { id: "Q-A-06", order: 36, typeCode: "A", text: "写真や映像を使って、印象に残る場面や作品を作る" },
] as const;

export interface AnswerOption {
  value: 1 | 2 | 3 | 4 | 5;
  label: string;
}

export const ANSWER_OPTIONS: readonly AnswerOption[] = [
  { value: 5, label: "とても興味がある" },
  { value: 4, label: "やや興味がある" },
  { value: 3, label: "どちらともいえない" },
  { value: 2, label: "あまり興味がない" },
  { value: 1, label: "まったく興味がない" },
] as const;

export const QUIZ_INSTRUCTION =
  "次のような活動をするとしたら、どの程度興味がありますか。経験があるか、得意かどうかではなく、「やってみたい」「興味がある」という気持ちを基準に答えてください。";
