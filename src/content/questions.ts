// 質問定義。正本: docs/14_question_bank.md（QBank-0.3）。質問文を変更する場合は正本を先に更新する。
import type { TypeCode } from "./types";

export interface Question {
  id: string;
  order: number;
  typeCode: TypeCode;
  text: string;
}

export const QUESTION_BANK_VERSION = "QBank-0.3";

export const QUESTIONS: readonly Question[] = [
  { id: "Q-I-01", order: 1, typeCode: "I", text: "ニュースで気になる出来事を見ると、「なぜそうなったのか」まで調べたくなる。" },
  { id: "Q-S-01", order: 2, typeCode: "S", text: "人に何かを教えて、相手が「分かった」という顔をするとうれしくなる。" },
  { id: "Q-R-01", order: 3, typeCode: "R", text: "ボールペンや目覚まし時計など、身近な物の中がどうなっているのか、分解して確かめたくなる。" },
  { id: "Q-A-01", order: 4, typeCode: "A", text: "何かを作るとき、完成形を思い描きながら、自分なりの工夫を加えたくなる。" },
  { id: "Q-C-01", order: 5, typeCode: "C", text: "引き出しや本棚を、自分で決めたルールに沿って分類して片づけるのが好きだ。" },
  { id: "Q-E-01", order: 6, typeCode: "E", text: "友人と出かけるとき、行き先や予定を自分から提案することが多い。" },
  { id: "Q-A-02", order: 7, typeCode: "A", text: "ノートや資料を作るとき、色や配置にこだわりたくなる。" },
  { id: "Q-R-02", order: 8, typeCode: "R", text: "家具や棚の組み立ては、面倒というより楽しい作業だと感じる。" },
  { id: "Q-E-02", order: 9, typeCode: "E", text: "話し合いがまとまらないとき、方向性を示して前に進めたくなる。" },
  { id: "Q-I-02", order: 10, typeCode: "I", text: "家電や乗り物がどういう仕組みで動いているのか、気になることがある。" },
  { id: "Q-S-02", order: 11, typeCode: "S", text: "友人や家族から相談されると、じっくり話を聞きたくなる。" },
  { id: "Q-C-02", order: 12, typeCode: "C", text: "予定は手帳やアプリにまとめて、先の見通しを立てておきたい。" },
  { id: "Q-R-03", order: 13, typeCode: "R", text: "身の回りの物に使いにくいところがあると、もっと扱いやすくなるよう工夫したくなる。" },
  { id: "Q-A-03", order: 14, typeCode: "A", text: "文章を書くとき、ありきたりな言い回しより自分らしい表現を探したくなる。" },
  { id: "Q-S-03", order: 15, typeCode: "S", text: "困っていそうな人に気づくと、何か手伝えることはないかと考える。" },
  { id: "Q-E-03", order: 16, typeCode: "E", text: "自分がいいと思ったものを人にすすめ、実際に使ってもらえるとうれしい。" },
  { id: "Q-C-03", order: 17, typeCode: "C", text: "お金の出入りを記録して、数字がきちんと合うとすっきりする。" },
  { id: "Q-I-03", order: 18, typeCode: "I", text: "会話の中で知らない言葉が出てくると、あとで意味を調べずにはいられない。" },
  { id: "Q-S-04", order: 19, typeCode: "S", text: "輪に入りづらそうな人がいると、声をかけたくなる。" },
  { id: "Q-E-04", order: 20, typeCode: "E", text: "意見が分かれたとき、自分の案に賛成してもらえるよう伝え方を工夫するのが好きだ。" },
  { id: "Q-I-04", order: 21, typeCode: "I", text: "パズルや謎解きは、答えを見るより自分で考え抜きたい。" },
  { id: "Q-C-04", order: 22, typeCode: "C", text: "作業を終えたあと、決められた項目がすべてそろっているか、順番に確認したくなる。" },
  { id: "Q-A-04", order: 23, typeCode: "A", text: "写真を撮るとき、構図や光の入り方を工夫したくなる。" },
  { id: "Q-R-04", order: 24, typeCode: "R", text: "新しい道具を手に入れたら、説明書を読むより先に触って使い方を覚えたい。" },
  { id: "Q-E-05", order: 25, typeCode: "E", text: "行事やイベントでは、全体を取りまとめる役割に気持ちが向く。" },
  { id: "Q-C-05", order: 26, typeCode: "C", text: "やり方が決まっていることは、その手順どおりに正確に進めたい。" },
  { id: "Q-A-05", order: 27, typeCode: "A", text: "部屋の模様替えで、家具の配置や色の組み合わせを考えるのが楽しい。" },
  { id: "Q-R-05", order: 28, typeCode: "R", text: "包丁やはさみなどの道具を、思いどおりに使いこなせると気持ちがいい。" },
  { id: "Q-I-05", order: 29, typeCode: "I", text: "グラフや数字を見ると、そこからどんな傾向が読み取れるか考えたくなる。" },
  { id: "Q-S-05", order: 30, typeCode: "S", text: "誰かの誕生日やお祝いを、喜んでもらえるように準備するのが好きだ。" },
  { id: "Q-C-06", order: 31, typeCode: "C", text: "スマホやパソコンの写真やファイルを、あとで探しやすいように整理している。" },
  { id: "Q-I-06", order: 32, typeCode: "I", text: "天気や体の不思議など、身近な科学の話を読むのが好きだ。" },
  { id: "Q-E-06", order: 33, typeCode: "E", text: "まだ誰も始めていないことに、自分が先頭に立って取り組んでみたい。" },
  { id: "Q-S-06", order: 34, typeCode: "S", text: "身近な人ががんばっていると、そばで応援したくなる。" },
  { id: "Q-R-06", order: 35, typeCode: "R", text: "植物や生き物の世話を、手間をかけて続けるのが苦にならない。" },
  { id: "Q-A-06", order: 36, typeCode: "A", text: "好きな音楽や物語に触れると、自分でも何かを表現してみたくなる。" },
] as const;

export interface AnswerOption {
  value: 1 | 2 | 3 | 4 | 5;
  label: string;
}

export const ANSWER_OPTIONS: readonly AnswerOption[] = [
  { value: 5, label: "とてもあてはまる" },
  { value: 4, label: "ややあてはまる" },
  { value: 3, label: "どちらともいえない" },
  { value: 2, label: "あまりあてはまらない" },
  { value: 1, label: "まったくあてはまらない" },
] as const;

export const QUIZ_INSTRUCTION =
  "ふだんの自分に近いものを選んでください。経験がないことは、その場面にいたらどう感じそうかで答えてください。正解・不正解はありません。";
