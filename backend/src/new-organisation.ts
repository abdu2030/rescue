import { AccountStore } from "./accounts/account-store";
import { openAccounts } from "./accounts/accounts.module";
import { OrganisationsService } from "./accounts/organisations.service";
import { loadEnvironment } from "./config/app-environment";
import { ChangeStore } from "./sync/change-store";

/**
 * Makes an organisation and the invitation of its first administrator. Only the
 * person who runs the server can do that, and there is no address for it.
 *
 *     npm run organisation -- "Name of it" admin@example.org [org_id]
 */
function main([name, email, id]: string[]): void {
  if (!name || !email) {
    throw new Error("Needs a name and the e-mail address of an administrator.");
  }
  const file = openAccounts(loadEnvironment());
  try {
    const { organisationId, invitation } = new OrganisationsService(
      new AccountStore(file),
      new ChangeStore(file),
    ).create(name, email, id);
    process.stdout.write(
      [
        `Organisation: ${organisationId}`,
        `Code for ${email}: ${invitation.code}`,
        `It works once, until ${invitation.expiresAt}.`,
        "",
      ].join("\n"),
    );
  } finally {
    file.close();
  }
}

main(process.argv.slice(2));
