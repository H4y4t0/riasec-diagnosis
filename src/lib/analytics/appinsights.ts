import type { AnalyticsSink } from "./events";

// SDKは接続文字列がある場合のみ動的importする（未設定時はバンドル読込も通信もしない）。
// Cookie・SDKストレージ・自動収集（Ajax/Fetch/例外/ページ滞在）はすべて無効化する。
export async function createAppInsightsSink(connectionString: string): Promise<AnalyticsSink> {
  const { ApplicationInsights } = await import("@microsoft/applicationinsights-web");
  const ai = new ApplicationInsights({
    config: {
      connectionString,
      disableCookiesUsage: true,
      isStorageUseDisabled: true,
      isCookieUseDisabled: true,
      enableAutoRouteTracking: false,
      autoTrackPageVisitTime: false,
      disableAjaxTracking: true,
      disableFetchTracking: true,
      disableExceptionTracking: true,
      disableCorrelationHeaders: true,
      disableTelemetry: false,
    },
  });
  ai.loadAppInsights();
  return {
    pageView(path) {
      ai.trackPageView({ name: path, uri: path });
    },
    event(name) {
      ai.trackEvent({ name });
    },
  };
}
