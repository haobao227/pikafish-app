export interface EngineLease {
  setPositionAndGo(fen: string): Promise<void>;
  stop(): Promise<void>;
  dispose(): Promise<void>;
}
