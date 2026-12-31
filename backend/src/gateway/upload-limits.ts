/**
 * How many messages one phone may hand over in a minute, as between phones. It
 * is only a protection against a phone with a mistake. Everybody can make new
 * keys, so an attack has to be stopped in front of this server.
 */
export class UploadLimits {
  static readonly perMinute = 200;
  private static readonly minute = 60 * 1000;

  private readonly windows = new Map<
    string,
    { since: number; count: number }
  >();

  /** Returns after how many seconds the phone may come again, or 0 for now. */
  take(deviceId: string, messages: number, now: Date): number {
    const time = now.getTime();
    for (const [device, window] of this.windows) {
      // They are in the order of their beginning.
      if (time - window.since < UploadLimits.minute) break;
      this.windows.delete(device);
    }
    const window = this.windows.get(deviceId) ?? { since: time, count: 0 };
    if (window.count + messages > UploadLimits.perMinute) {
      return Math.ceil((window.since + UploadLimits.minute - time) / 1000);
    }
    window.count += messages;
    this.windows.set(deviceId, window);
    return 0;
  }
}
