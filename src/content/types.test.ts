import { describe, expect, it } from "vitest";
import { TYPE_DEFINITIONS } from "./types";

describe("TYPE_DEFINITIONS", () => {
  it("has six types in R/I/A/S/E/C order with unique animals", () => {
    expect(TYPE_DEFINITIONS.map((t) => t.code).join("")).toBe("RIASEC");
    expect(new Set(TYPE_DEFINITIONS.map((t) => t.animal)).size).toBe(6);
  });
});
