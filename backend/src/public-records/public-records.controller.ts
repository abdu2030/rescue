import { Controller, Get, Query, UseFilters } from "@nestjs/common";

import { RefusalFilter } from "../accounts/refusal";
import { SignedPublicRecords } from "../protocol/public-records";
import { PublicRecords } from "./public-records.service";

/** Open to everybody, because a warning is for everybody. */
@Controller("api/mobile/reference")
@UseFilters(RefusalFilter)
export class PublicRecordsController {
  constructor(private readonly records: PublicRecords) {}

  @Get()
  page(@Query() query: unknown): SignedPublicRecords {
    return this.records.page(query);
  }
}
