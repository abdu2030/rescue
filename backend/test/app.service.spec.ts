import { AppService } from "../src/app.service";

describe("AppService", () => {
  it("returns health without exposing secrets", () => {
    const service = new AppService();

    expect(service.health()).toEqual({
      status: "ok",
      service: "rescuemesh-backend",
      environment: expect.any(String),
    });
    expect(JSON.stringify(service.health())).not.toContain("secret");
  });
});
