import { loadEnvironment } from "../src/config/app-environment";

describe("loadEnvironment", () => {
  it("accepts all supported deployment environments", () => {
    for (const name of ["development", "staging", "exercise", "production"]) {
      const environment = loadEnvironment({
        RESCUEMESH_ENV: name,
        PORT: "3000",
        RESCUEMESH_JWT_SECRET: "test-secret",
      });

      expect(environment.name).toBe(name);
    }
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
