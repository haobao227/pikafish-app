export function uciToChineseFallback(move: string): string {
  return move;
}

export function pvToChineseFallback(pv: string[]): string[] {
  return pv.map(uciToChineseFallback);
}
