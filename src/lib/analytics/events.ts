// 承認済みの固定イベント（ADR-008）。イベントはプロパティを持たない。
// 回答・スコア・2文字コード・自由入力・個人識別子は型レベルでも送れない設計とする。
export const FIXED_EVENTS = ["diagnosis_start", "diagnosis_complete", "card_save"] as const;
export type FixedEventName = (typeof FIXED_EVENTS)[number];

export interface AnalyticsSink {
  pageView(path: string): void;
  event(name: FixedEventName): void;
}

// 接続文字列がない/SDK読込失敗でも診断は正常動作するため、既定はno-op。
let sink: AnalyticsSink | null = null;

export function setAnalyticsSink(next: AnalyticsSink | null): void {
  sink = next;
}

function safe(fn: () => void): void {
  try {
    fn();
  } catch {
    // 計測の失敗は診断機能へ影響させない。内容もログへ出さない。
  }
}

export function trackPageView(pathname: string): void {
  // クエリ・ハッシュは含めず、パス部分だけを渡す。
  const path = pathname.split(/[?#]/)[0] || "/";
  safe(() => sink?.pageView(path));
}

export function trackEvent(name: FixedEventName): void {
  if (!FIXED_EVENTS.includes(name)) return;
  safe(() => sink?.event(name));
}
