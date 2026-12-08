"use client";

import { usePathname } from "next/navigation";
import { useEffect } from "react";
import { setAnalyticsSink, trackPageView } from "../lib/analytics/events";

// ビルド時に埋め込まれる公開用の接続文字列。未設定ならSDKを読み込まない。
const CONNECTION_STRING = process.env.NEXT_PUBLIC_APPINSIGHTS_CONNECTION_STRING;

export function Analytics() {
  const pathname = usePathname();

  useEffect(() => {
    if (!CONNECTION_STRING) return;
    let cancelled = false;
    import("../lib/analytics/appinsights")
      .then((m) => m.createAppInsightsSink(CONNECTION_STRING))
      .then((sink) => {
        if (!cancelled) {
          setAnalyticsSink(sink);
          trackPageView(window.location.pathname);
        }
      })
      .catch(() => {
        // SDKの読込失敗時は計測なしで継続する。
      });
    return () => {
      cancelled = true;
      setAnalyticsSink(null);
    };
  }, []);

  useEffect(() => {
    trackPageView(pathname);
  }, [pathname]);

  return null;
}
