import { Controller, Get, Param, Res, UseFilters } from "@nestjs/common";

import { Refusal, RefusalFilter } from "../accounts/refusal";
import { PublicRecords } from "../public-records/public-records.service";
import { DownloadFolder } from "./download-folder";

/** What is needed of the answer of Express. */
interface Response {
  headersSent: boolean;
  status(code: number): Response;
  setHeader(name: string, value: string): unknown;
  json(body: unknown): unknown;
  destroy(): unknown;
  sendFile(
    path: string,
    options: Record<string, unknown>,
    onEnd: (error?: Error & { status?: number }) => void,
  ): void;
}

/**
 * Maps and languages, open to everybody like the records that name them. A phone
 * can ask for the rest of a file after a broken line.
 */
@Controller("api/mobile/downloads")
@UseFilters(RefusalFilter)
export class DownloadsController {
  constructor(
    private readonly records: PublicRecords,
    private readonly folder: DownloadFolder,
  ) {}

  @Get("*path")
  send(@Param("path") parts: string[], @Res() response: Response): void {
    const path = parts.join("/");
    // So a file that was taken back is gone at once, and nobody can look around
    // in the folder.
    if (!this.records.offers(path)) throw new Refusal("notFound");

    // Everybody gets the same, and the phone knows the hash. So any store on the
    // way may help.
    response.setHeader("Cache-Control", "public, max-age=86400");
    const { root } = this.folder;
    response.sendFile(path, { root, cacheControl: false }, (error) => {
      if (!error) return;
      // In the middle of the file there is nothing left to say.
      if (response.headersSent) return void response.destroy();
      response.setHeader("Cache-Control", "no-store");
      const refusal = new Refusal(
        error.status === 416 ? "notValid" : "notFound",
      );
      response
        .status(error.status === 416 ? 416 : refusal.getStatus())
        .json(refusal.getResponse());
    });
  }
}
