import { isIncidentChange } from "../src/protocol/incident-change";
import { readFixture } from "./support/test-phone";

const { good, bad, cases } = readFixture<{
  good: Record<string, object>;
  bad: Record<string, object>;
  cases: { name: string; changes: { messageId: string }[] }[];
}>("incident-changes.v1.json");

describe("a change about an emergency", () => {
  it.each(Object.entries(good))("can be: %s", (_, content) => {
    expect(isIncidentChange(content)).toBe(true);
  });

  it.each(Object.entries(bad))("cannot be: %s", (_, content) => {
    expect(isIncidentChange(content)).toBe(false);
  });

  it("is good in every case that the phones put together", () => {
    for (const { changes } of cases) {
      for (const { messageId, ...content } of changes) {
        expect(messageId).toMatch(/^msg_[0-9a-f]{32}$/);
        const incidentId = `inc_${"5".repeat(32)}`;
        expect(isIncidentChange({ incidentId, ...content })).toBe(true);
      }
    }
  });

  it("is an object with objects in it", () => {
    for (const content of [null, [], "text", { ...good, changes: [] }]) {
      expect(isIncidentChange(content)).toBe(false);
    }
  });
});
