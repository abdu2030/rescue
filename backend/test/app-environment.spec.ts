import { join } from "node:path";

import { loadEnvironment } from "../src/config/app-environment";

const storage = {
  RESCUEMESH_DATA_DIR: "/srv/rescuemesh",
  RESCUEMESH_SERVER_KEY_FILE: "/run/secrets/server.pem",
  RESCUEMESH_CENTRE_ID: "org_x",
  RESCUEMESH_CENTRE_KEY: "x",
};

describe("loadEnvironment", () => {
  it("accepts all supported deployment environments", () => {
    for (const name of ["development", "staging", "exercise", "production"]) {
      const environment = loadEnvironment({
        RESCUEMESH_ENV: name,
        PORT: "3000",
        ...storage,
      });

      expect(environment.name).toBe(name);
    }
  });

  it("lets only developers go without a key and a place for reports", () => {
    expect(loadEnvironment({})).toMatchObject({
      dataDirectory: "data",
      serverKeyFile: undefined,
      centre: { organisationId: "org_rescuemesh_test_centre" },
    });
    for (const variable of [
      "RESCUEMESH_DATA_DIR",
      "RESCUEMESH_SERVER_KEY_FILE",
    ]) {
      expect(() =>
        loadEnvironment({
          RESCUEMESH_ENV: "exercise",
          ...storage,
          [variable]: "",
        }),
      ).toThrow(`${variable} is required in exercise.`);
    }
  });

  it("keeps the files for downloads beside the reports, or elsewhere", () => {
    const folderWith = (more: Record<string, string>): string =>
      loadEnvironment({ ...storage, ...more }).downloadsDirectory;
    expect(folderWith({})).toBe(join("/srv/rescuemesh", "downloads"));
    expect(folderWith({ RESCUEMESH_DOWNLOADS_DIR: "/srv/maps" })).toBe(
      "/srv/maps",
    );
  });

  it("never uses the test centre for real reports", () => {
    const production = {
      RESCUEMESH_ENV: "production",
      ...storage,
    };

    for (const variable of ["RESCUEMESH_CENTRE_ID", "RESCUEMESH_CENTRE_KEY"]) {
      expect(() =>
        loadEnvironment({ ...production, [variable]: undefined }),
      ).toThrow("required together");
    }
    expect(loadEnvironment(production).centre).toEqual({
      organisationId: "org_x",
      publicKey: "x",
    });
  });

  it("lets a phone without internet go on for three days, or as set", () => {
    const hour = 60 * 60 * 1000;
    const graceOf = (hours?: string): number =>
      loadEnvironment({ RESCUEMESH_OFFLINE_GRACE_HOURS: hours }).offlineGrace;

    expect(graceOf()).toBe(72 * hour);
    expect(graceOf("0")).toBe(0);
    expect(graceOf("720")).toBe(720 * hour);
    for (const wrong of ["", "-1", "1.5", "721", "long"]) {
      expect(() => graceOf(wrong)).toThrow("RESCUEMESH_OFFLINE_GRACE_HOURS");
    }
  });

  it("rejects unsupported environments", () => {
    expect(() =>
      loadEnvironment({ RESCUEMESH_ENV: "demo", PORT: "3000" }),
    ).toThrow("Unsupported RESCUEMESH_ENV");
  });
  it("ignores unrelated NODE_ENV values when RESCUEMESH_ENV is absent", () => {
    const environment = loadEnvironment({ NODE_ENV: "test", PORT: "3000" });

    expect(environment.name).toBe("development");
  });
});
