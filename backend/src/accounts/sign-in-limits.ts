/**
 * How often somebody may try the password of one account. The limit for each
 * internet address has to stand in front of this server.
 *
 * Whoever knows an address can use up the tries of its owner. Phones that are
 * signed in go on working then.
 */
export class SignInLimits {
  static readonly mostTries = 10;
  static readonly time = 15 * 60 * 1000;

  private readonly windows = new Map<
    string,
    { since: number; tries: number }
  >();

  /** Counts a try, and returns after how many seconds it is allowed, or 0. */
  take(email: string, now: Date): number {
    const time = now.getTime();
    for (const [known, window] of this.windows) {
      // They are in the order of their beginning.
      if (time - window.since < SignInLimits.time) break;
      this.windows.delete(known);
    }
    const window = this.windows.get(email) ?? { since: time, tries: 0 };
    if (window.tries >= SignInLimits.mostTries) {
      return Math.ceil((window.since + SignInLimits.time - time) / 1000);
    }
    window.tries++;
    this.windows.set(email, window);
    return 0;
  }

  /** The password was right. */
  forget(email: string): void {
    this.windows.delete(email);
  }
}
