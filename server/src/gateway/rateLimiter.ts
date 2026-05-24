export interface RateLimitOptions {
  maxMessages: number;
  windowMs: number;
}

export class FixedWindowRateLimiter {
  private windowStartedAt = 0;
  private count = 0;

  constructor(
    private readonly options: RateLimitOptions,
    private readonly now: () => number = () => Date.now()
  ) {}

  accept(): boolean {
    const currentTime = this.now();

    if (currentTime - this.windowStartedAt >= this.options.windowMs) {
      this.windowStartedAt = currentTime;
      this.count = 0;
    }

    this.count += 1;
    return this.count <= this.options.maxMessages;
  }
}
