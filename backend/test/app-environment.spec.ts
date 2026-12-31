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
        RESCUEMESH_JWT_SECRET: "test-secret",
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

  it("never uses the test centre for real reports", () => {
    const production = {
      RESCUEMESH_ENV: "production",
      RESCUEMESH_JWT_SECRET: "test-secret",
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

  it("requires a JWT secret in production", () => {
    expect(() =>
      loadEnvironment({ RESCUEMESH_ENV: "production", PORT: "3000" }),
    ).toThrow("RESCUEMESH_JWT_SECRET is required in production.");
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
