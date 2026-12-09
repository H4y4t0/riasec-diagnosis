import { readFileSync } from "node:fs";
import { afterEach, describe, expect, it } from "vitest";
import { pageViewPayload } from "./appinsights";
import { FIXED_EVENTS, setAnalyticsSink, trackEvent, trackPageView, type AnalyticsSink } from "./events";

function recorder() {
  const calls: string[] = [];
  const sink: AnalyticsSink = { pageView: (p) => calls.push(`pv:${p}`), event: (n) => calls.push(`ev:${n}`) };
  return { calls, sink };
}

afterEach(() => setAnalyticsSink(null));

describe("analytics events", () => {
  it("defines exactly the approved fixed events", () => {
    expect([...FIXED_EVENTS]).toEqual(["diagnosis_start", "diagnosis_complete", "card_save"]);
  });

  it("is a no-op without a sink (no connection string)", () => {
    expect(() => { trackPageView("/"); trackEvent("diagnosis_start"); }).not.toThrow();
  });

  it("sends fixed events and path-only page views", () => {
    const { calls, sink } = recorder();
    setAnalyticsSink(sink);
    trackPageView("/diagnosis/?a=1#x");
    trackEvent("diagnosis_complete");
    expect(calls).toEqual(["pv:/diagnosis/", "ev:diagnosis_complete"]);
  });

  it("ignores unknown event names", () => {
    const { calls, sink } = recorder();
    setAnalyticsSink(sink);
    trackEvent("RI" as never);
    expect(calls).toEqual([]);
  });

  it("swallows sink failures", () => {
    setAnalyticsSink({ pageView: () => { throw new Error("x"); }, event: () => { throw new Error("x"); } });
    expect(() => { trackPageView("/"); trackEvent("card_save"); }).not.toThrow();
  });

  it("SDK is configured without cookies/storage and trackEvent carries no properties", () => {
    const src = readFileSync("src/lib/analytics/appinsights.ts", "utf8");
    for (const s of ["disableCookiesUsage: true", "isStorageUseDisabled: true", "isCookieUseDisabled: true",
      "disableAjaxTracking: true", "disableFetchTracking: true", "disableExceptionTracking: true"]) {
      expect(src).toContain(s);
    }
    expect(src).toContain("ai.trackEvent({ name })");
  });

  it("Quiz sends only argument-less fixed events (no answers/scores/code)", () => {
    const quiz = readFileSync("src/components/Quiz.tsx", "utf8");
    const calls = quiz.match(/trackEvent\([^)]*\)/g) ?? [];
    expect(calls.sort()).toEqual(['trackEvent("diagnosis_complete")', 'trackEvent("diagnosis_start")']);
  });
});

describe("pageViewPayload (SRC-002)", () => {
  it("リファラーを送らない（refUriは空）で、パス以外を含まない", () => {
    expect(pageViewPayload("/diagnosis/")).toEqual({ name: "/diagnosis/", uri: "/diagnosis/", refUri: "" });
  });
});
