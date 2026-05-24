import type { MultiPv } from '../protocol/messages.js';

interface RuntimeClock {
  now(): number;
}

export interface RuntimeSessionSnapshot {
  id: number;
  authorized: boolean;
  active: boolean;
  currentFen?: string;
  multipv?: MultiPv;
  connectedMs: number;
  lastMessageMs?: number;
}

export interface RuntimeSnapshot {
  uptimeMs: number;
  connections: {
    active: number;
    authorized: number;
    totalAccepted: number;
    rejectedCapacity: number;
    rejectedUnauthorized: number;
    rateLimited: number;
  };
  sessions: RuntimeSessionSnapshot[];
}

export class ServerRuntimeState {
  private readonly now: () => number;
  private readonly startedAtMs: number;
  private readonly sessions = new Map<number, RuntimeSession>();
  private nextSessionId = 1;
  private totalAccepted = 0;
  private rejectedCapacity = 0;
  private rejectedUnauthorized = 0;
  private rateLimited = 0;

  constructor(clock: RuntimeClock = { now: () => Date.now() }) {
    this.now = clock.now;
    this.startedAtMs = this.now();
  }

  get activeConnections(): number {
    return this.sessions.size;
  }

  openConnection(): RuntimeConnectionHandle {
    const id = this.nextSessionId;
    this.nextSessionId += 1;
    this.totalAccepted += 1;
    this.sessions.set(id, {
      id,
      authorized: false,
      active: false,
      connectedAtMs: this.now()
    });

    return new RuntimeConnectionHandle(id, this);
  }

  recordCapacityRejection(): void {
    this.rejectedCapacity += 1;
  }

  recordUnauthorizedRejection(): void {
    this.rejectedUnauthorized += 1;
  }

  recordRateLimit(): void {
    this.rateLimited += 1;
  }

  snapshot(nowMs = this.now()): RuntimeSnapshot {
    const sessions = [...this.sessions.values()].map((session) => ({
      id: session.id,
      authorized: session.authorized,
      active: session.active,
      currentFen: session.currentFen,
      multipv: session.multipv,
      connectedMs: Math.max(0, nowMs - session.connectedAtMs),
      lastMessageMs:
        session.lastMessageAtMs === undefined
          ? undefined
          : Math.max(0, nowMs - session.lastMessageAtMs)
    }));

    return {
      uptimeMs: Math.max(0, nowMs - this.startedAtMs),
      connections: {
        active: sessions.length,
        authorized: sessions.filter((session) => session.authorized).length,
        totalAccepted: this.totalAccepted,
        rejectedCapacity: this.rejectedCapacity,
        rejectedUnauthorized: this.rejectedUnauthorized,
        rateLimited: this.rateLimited
      },
      sessions
    };
  }

  markAuthorized(id: number): void {
    const session = this.sessions.get(id);
    if (session !== undefined) {
      session.authorized = true;
      session.lastMessageAtMs = this.now();
    }
  }

  markMessage(id: number): void {
    const session = this.sessions.get(id);
    if (session !== undefined) {
      session.lastMessageAtMs = this.now();
    }
  }

  markActive(id: number, fen: string, multipv: MultiPv): void {
    const session = this.sessions.get(id);
    if (session !== undefined) {
      session.active = true;
      session.currentFen = fen;
      session.multipv = multipv;
      session.lastMessageAtMs = this.now();
    }
  }

  markPosition(id: number, fen: string): void {
    const session = this.sessions.get(id);
    if (session !== undefined) {
      session.currentFen = fen;
      session.lastMessageAtMs = this.now();
    }
  }

  markIdle(id: number): void {
    const session = this.sessions.get(id);
    if (session !== undefined) {
      session.active = false;
      session.lastMessageAtMs = this.now();
    }
  }

  closeConnection(id: number): void {
    this.sessions.delete(id);
  }
}

export class RuntimeConnectionHandle {
  constructor(
    private readonly id: number,
    private readonly state: ServerRuntimeState
  ) {}

  markMessage(): void {
    this.state.markMessage(this.id);
  }

  authorize(): void {
    this.state.markAuthorized(this.id);
  }

  markActive(fen: string, multipv: MultiPv): void {
    this.state.markActive(this.id, fen, multipv);
  }

  markPosition(fen: string): void {
    this.state.markPosition(this.id, fen);
  }

  markIdle(): void {
    this.state.markIdle(this.id);
  }

  close(): void {
    this.state.closeConnection(this.id);
  }
}

interface RuntimeSession {
  id: number;
  authorized: boolean;
  active: boolean;
  connectedAtMs: number;
  lastMessageAtMs?: number;
  currentFen?: string;
  multipv?: MultiPv;
}
