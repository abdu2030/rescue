/** The beginning of a map file says where everything in it is. */
export const mapHeadBytes = 127;

/** Phones read the beginning and the first list of a map in one piece. */
const firstPartBytes = 16_384;
const highestZoom = 22;

/**
 * Whether phones can draw this file: a PMTiles archive, version 3, with vector
 * tiles. The phones have the same rules, see `docs/protocol/map-packages-v1.md`.
 *
 * @param head the first {@link mapHeadBytes} bytes
 * @param size of the whole file
 */
export function isMapFile(head: Buffer, size: number): boolean {
  if (
    head.length < mapHeadBytes ||
    head.toString("latin1", 0, 7) !== "PMTiles" ||
    head[7] !== 3
  ) {
    return false;
  }
  const placeAt = (at: number): { from: number; length: number } => ({
    from: Number(head.readBigUInt64LE(at)),
    length: Number(head.readBigUInt64LE(at + 8)),
  });
  const list = placeAt(8);
  const words = placeAt(24);
  const moreLists = placeAt(40);
  const tiles = placeAt(56);
  const isInside = [list, words, moreLists, tiles].every(
    ({ from, length }) =>
      length === 0 || (from >= mapHeadBytes && from + length <= size),
  );
  const isPacked = [head[97], head[98]].every((it) => it === 1 || it === 2);
  const [from = 0, to = 0] = [head[100], head[101]];
  const [west, south, east, north] = [102, 106, 110, 114].map((at) =>
    head.readInt32LE(at),
  ) as [number, number, number, number];
  return (
    isInside &&
    list.length > 0 &&
    list.from + list.length <= firstPartBytes &&
    tiles.length > 0 &&
    isPacked &&
    // Vector tiles. Pictures would need far more space.
    head[99] === 1 &&
    from <= to &&
    to <= highestZoom &&
    west >= -180e7 &&
    west < east &&
    east <= 180e7 &&
    south >= -90e7 &&
    south < north &&
    north <= 90e7
  );
}
