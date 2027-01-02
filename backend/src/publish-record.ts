import { readFileSync } from "node:fs";

import { AccountStore } from "./accounts/account-store";
import { openAccounts } from "./accounts/accounts.module";
import { loadEnvironment } from "./config/app-environment";
import { DownloadFolder } from "./downloads/download-folder";
import { hasOnly } from "./protocol/message-envelope";
import { PublicRecordStore } from "./public-records/public-record-store";
import {
  Publication,
  PublicRecords,
} from "./public-records/public-records.service";
import { identityOf } from "./server-identity/server-identity.module";
import { ChangeStore } from "./sync/change-store";

/**
 * Tells everybody something, such as an alert or new emergency numbers. Only the
 * person who runs the server can do that, and there is no address for it.
 *
 *     npm run record -- alert.json
 *     npm run record -- --remove alert/alert_bole_rain
 *
 * The file of a map or a language has to be in the folder for downloads before.
 */
function main([first, subject]: string[]): void {
  if (!first || (first === "--remove" && !subject)) {
    throw new Error("Needs a file, or --remove and the subject.");
  }
  const environment = loadEnvironment();
  if (!environment.serverKeyFile) {
    throw new Error(
      "Needs RESCUEMESH_SERVER_KEY_FILE. No phone believes less.",
    );
  }
  const file = openAccounts(environment);
  try {
    const records = new PublicRecords(
      new PublicRecordStore(file),
      new AccountStore(file),
      new ChangeStore(file),
      identityOf(environment),
      { isExercise: environment.name !== "production" },
    );
    if (first !== "--remove") {
      const folder = new DownloadFolder(environment.downloadsDirectory);
      const said = records.publish(folder.withFile(read(first)));
      process.stdout.write(`Published: ${said}\n`);
    } else if (subject && records.withdraw(subject)) {
      process.stdout.write(`Removed: ${subject}\n`);
    } else {
      throw new Error("There is no such record.");
    }
  } finally {
    file.close();
  }
}

function read(path: string): Publication {
  const content: unknown = JSON.parse(readFileSync(path, "utf8"));
  const isPublication =
    hasOnly(content, ["payloadType", "payload"]) ||
    (hasOnly(content, ["payloadType", "payload", "expiresAt"]) &&
      typeof content.expiresAt === "string");
  if (!isPublication || typeof content.payloadType !== "string") {
    throw new Error(
      "The file needs payloadType, payload, and maybe expiresAt.",
    );
  }
  return content as unknown as Publication;
}

main(process.argv.slice(2));
