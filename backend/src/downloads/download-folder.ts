import { createHash } from "node:crypto";
import { closeSync, fstatSync, openSync, readSync } from "node:fs";
import { resolve } from "node:path";

import { isMapFile, mapHeadBytes } from "../protocol/map-file";
import { isRecord } from "../protocol/message-envelope";
import { downloadType } from "../protocol/public-records";
import { Publication } from "../public-records/public-records.service";

/** The files that whoever runs the server put there for everybody. */
export class DownloadFolder {
  readonly root: string;

  constructor(folder: string) {
    this.root = resolve(folder);
  }

  /**
   * Adds what a phone needs to check the file: its size and its hash. Throws an
   * error that says what is wrong with the file, because each phone would load
   * all of it before it finds out.
   */
  withFile(publication: Publication): Publication {
    const { payloadType, payload } = publication;
    if (payloadType !== downloadType || !isRecord(payload)) return publication;

    const { path } = payload;
    // The rules for a path are those of the record, which are checked later.
    if (typeof path !== "string" || path.split("/").includes("..")) {
      throw new Error("The payload needs the path of a file.");
    }
    const found = this.read(path);
    if (payload.kind === "map" && !found.isMap) {
      throw new Error(`No phone can draw ${path}.`);
    }
    for (const field of ["bytes", "sha256"] as const) {
      const said = payload[field];
      if (said !== undefined && said !== found[field]) {
        throw new Error(`${field} is not that of ${path}.`);
      }
    }
    const { bytes, sha256 } = found;
    return { ...publication, payload: { ...payload, bytes, sha256 } };
  }

  private read(path: string): {
    bytes: number;
    sha256: string;
    isMap: boolean;
  } {
    let file: number;
    try {
      file = openSync(resolve(this.root, path), "r");
    } catch {
      throw new Error(`There is no ${path} in ${this.root}.`);
    }
    try {
      const bytes = fstatSync(file).size;
      const hash = createHash("sha256");
      const part = Buffer.alloc(1024 * 1024);
      let head: Buffer | undefined;
      for (;;) {
        const length = readSync(file, part, 0, part.length, null);
        if (length === 0) break;
        head ??= Buffer.from(part.subarray(0, Math.min(length, mapHeadBytes)));
        hash.update(part.subarray(0, length));
      }
      return {
        bytes,
        sha256: hash.digest("hex"),
        isMap: head !== undefined && isMapFile(head, bytes),
      };
    } finally {
      closeSync(file);
    }
  }
}
