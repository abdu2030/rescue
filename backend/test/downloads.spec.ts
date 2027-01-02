import { createHash } from "node:crypto";
import { mkdirSync, mkdtempSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";

import { DownloadFolder } from "../src/downloads/download-folder";
import { isMapFile, mapHeadBytes } from "../src/protocol/map-file";
import { downloadType } from "../src/protocol/public-records";
import {
  Publication,
  PublicRecords,
} from "../src/public-records/public-records.service";
import { RunningServer, startServer } from "./support/running-server";
import { readFixture } from "./support/test-phone";

interface MapFixture {
  file: string;
  bytes: number;
  sha256: string;

  /** What to write over the good file, and where. */
  broken: { what: string; at: number; hex: string }[];
}

const fixture = readFixture<MapFixture>("map-file.v1.json");
const map = Buffer.from(fixture.file, "base64url");

const path = "maps/practice-1.pmtiles";
const offer = (changes: Record<string, unknown> = {}): Publication => ({
  payloadType: downloadType,
  payload: {
    downloadId: "download_map_practice",
    kind: "map",
    name: "Practice",
    version: 1,
    madeOn: "2026-07-24",
    endsOn: "2027-01-24",
    path,
    ...changes,
  },
});

function put(folder: string, name: string, content: Buffer): void {
  mkdirSync(join(folder, "maps"), { recursive: true });
  writeFileSync(join(folder, name), content);
}

describe("a map file", () => {
  it("is what phones can draw", () => {
    expect(map).toHaveLength(fixture.bytes);
    expect(isMapFile(map, map.length)).toBe(true);
    expect(isMapFile(map.subarray(0, mapHeadBytes), map.length)).toBe(true);
  });

  it("is complete", () => {
    expect(isMapFile(map, map.length - 1)).toBe(false);
    expect(isMapFile(map.subarray(0, mapHeadBytes - 1), map.length)).toBe(
      false,
    );
    expect(isMapFile(Buffer.alloc(0), 0)).toBe(false);
  });

  it("has its first list in the part that phones read first", () => {
    const head = Buffer.from(map);
    const from = Number(head.readBigUInt64LE(8));
    for (const [end, isMap] of [
      [16_384, true],
      [16_385, false],
    ] as const) {
      head.writeBigUInt64LE(BigInt(end - from), 16);
      expect(isMapFile(head, 1_000_000)).toBe(isMap);
    }
  });

  it.each(fixture.broken.map(({ what, ...change }) => [what, change] as const))(
    "is none when it %s",
    (_, { at, hex }) => {
      const broken = Buffer.from(map);
      Buffer.from(hex, "hex").copy(broken, at);
      expect(isMapFile(broken, broken.length)).toBe(false);
    },
  );
});

describe("the folder for downloads", () => {
  let root: string;
  let folder: DownloadFolder;

  beforeEach(() => {
    root = mkdtempSync(join(tmpdir(), "rescuemesh-"));
    folder = new DownloadFolder(root);
    put(root, path, map);
  });
  afterEach(() => rmSync(root, { recursive: true }));

  it("adds what phones need to check a file", () => {
    const { bytes, sha256 } = fixture;
    const complete = offer({ bytes, sha256 });

    expect(folder.withFile(offer())).toEqual(complete);
    expect(folder.withFile(complete)).toEqual(complete);
  });

  it("reads files of any size to their end", () => {
    const large = Buffer.alloc(2 * 1024 * 1024 + 7, "a");
    put(root, "maps/am-1.json", large);

    const { payload } = folder.withFile(
      offer({ kind: "language", path: "maps/am-1.json" }),
    );

    expect(payload).toMatchObject({
      bytes: large.length,
      sha256: createHash("sha256").update(large).digest("hex"),
    });
  });

  it("refuses what each phone would load for nothing", () => {
    put(root, "maps/cut.pmtiles", map.subarray(0, 300));
    put(root, "maps/empty.pmtiles", Buffer.alloc(0));
    for (const [changes, problem] of [
      [{ path: "maps/cut.pmtiles" }, "No phone can draw"],
      [{ path: "maps/empty.pmtiles" }, "No phone can draw"],
      [{ path: "maps/other.pmtiles" }, "There is no"],
      [{ path: "maps/../../secret.pem" }, "needs the path"],
      [{ path: undefined }, "needs the path"],
      [{ bytes: 314 }, "bytes is not"],
      [{ sha256: "0".repeat(64) }, "sha256 is not"],
    ] as const) {
      expect(() => folder.withFile(offer(changes))).toThrow(problem);
    }
  });

  it("leaves all other records as they are", () => {
    const settings = { payloadType: "service.settings.published.v1" };
    const publication = { ...settings, payload: {} };
    expect(folder.withFile(publication)).toBe(publication);
  });
});

describe("GET /api/mobile/downloads", () => {
  let running: RunningServer;
  let records: PublicRecords;

  beforeAll(async () => {
    running = await startServer();
    records = running.app.get(PublicRecords);
    put(running.downloads, path, map);
    put(running.downloads, "maps/secret.pmtiles", map);
    records.publish(new DownloadFolder(running.downloads).withFile(offer()));
  });
  afterAll(() => running.stop());

  const get = (
    name: string,
    headers: Record<string, string> = {},
  ): Promise<Response> =>
    fetch(`${running.address}/api/mobile/downloads/${name}`, { headers });

  it("gives the whole file", async () => {
    const response = await get(path);

    expect(response.status).toBe(200);
    expect(response.headers.get("content-length")).toBe(String(map.length));
    expect(response.headers.get("cache-control")).toContain("public");
    expect(Buffer.from(await response.arrayBuffer())).toEqual(map);
  });

  it("gives the rest after a broken line", async () => {
    const response = await get(path, { range: "bytes=300-" });

    expect(response.status).toBe(206);
    expect(response.headers.get("content-range")).toBe("bytes 300-314/315");
    expect(Buffer.from(await response.arrayBuffer())).toEqual(
      map.subarray(300),
    );
  });

  it("has nothing after the end", async () => {
    const response = await get(path, { range: "bytes=315-" });

    expect(response.status).toBe(416);
    expect(response.headers.get("cache-control")).toBe("no-store");
    expect(await response.json()).toEqual({
      type: "refusal.v1",
      reason: "notValid",
    });
  });

  it.each([
    ["a file that nobody published", "maps/secret.pmtiles"],
    ["a folder", "maps"],
    ["a way out of the folder", "maps/..%2f..%2fserver.pem"],
    ["a way out with other strokes", "..%5cserver.pem"],
    ["nothing", ""],
  ])("does not give %s", async (_, name) => {
    const response = await get(name);

    expect(response.status).toBe(404);
    expect(response.headers.get("cache-control")).toBe("no-store");
    expect(await response.text()).not.toMatch(/rescuemesh-|ENOENT|\.[jt]s:/);
  });

  it("does not give a file that is gone, or was taken back", async () => {
    const other = { downloadId: "download_map_other", path: "maps/o.pmtiles" };
    const { bytes, sha256 } = fixture;
    records.publish(offer({ ...other, bytes, sha256 }));
    const missing = await get(other.path);
    expect(missing.status).toBe(404);
    expect(missing.headers.get("cache-control")).toBe("no-store");

    put(running.downloads, other.path, map);
    expect((await get(other.path)).status).toBe(200);

    records.withdraw("download/download_map_other");
    expect((await get(other.path)).status).toBe(404);
  });
});
