export interface EngineLease {
  setPositionAndGo(fen: string): Promise<void>;
  startPonder(fen: string): Promise<void>;
  ponderHit(fen: string): Promise<void>;
  stop(): Promise<void>;
  dispose(): Promise<void>;
}
