import { isPosition } from "../src/protocol/position";
import { readFixture } from "./support/test-phone";

const { good, bad } = readFixture<{
  good: Record<string, unknown>;
  bad: Record<string, unknown>;
}>("positions.v1.json");

describe("a position", () => {
  it.each(Object.entries(good))("can be: %s", (_, position) => {
    expect(isPosition(position)).toBe(true);
  });

  it.each(Object.entries(bad))("cannot be: %s", (_, position) => {
    expect(isPosition(position)).toBe(false);
  });
});
