import type { ParsedInfoLine } from './uciParser.js';
import { pvToChineseMoves } from './chineseMoves.js';

export interface AnalysisArrow {
  from: string;
  to: string;
  rank: ParsedInfoLine['multipv'];
}

export interface AnalysisLine {
  multipv: ParsedInfoLine['multipv'];
  depth: number;
  scoreCp?: number;
  mate?: number;
  pv: string[];
  pvCn: string[];
  arrows: AnalysisArrow[];
  raw: string;
}

export interface AnalysisUpdateMessage {
  type: 'analysis_update';
  fen: string;
  maxDepth: number;
  elapsedMs: number;
  nodes?: number;
  nps?: number;
  lines: AnalysisLine[];
  debug: {
    lineCount: number;
  };
}

export class AnalysisAggregator {
  private fen: string;
  private startedAtMs: number;
  private readonly latestLines = new Map<ParsedInfoLine['multipv'], ParsedInfoLine>();
  private maxDepth = 0;
  private nodes?: number;
  private nps?: number;

  constructor(fen: string) {
    this.fen = fen;
    this.startedAtMs = Date.now();
  }

  reset(fen: string): void {
    this.fen = fen;
    this.startedAtMs = Date.now();
    this.latestLines.clear();
    this.maxDepth = 0;
    this.nodes = undefined;
    this.nps = undefined;
  }

  accept(info: ParsedInfoLine): void {
    if (info.depth !== undefined) {
      this.maxDepth = Math.max(this.maxDepth, info.depth);
    }

    if (info.nodes !== undefined) {
      this.nodes = info.nodes;
    }

    if (info.nps !== undefined) {
      this.nps = info.nps;
    }

    if (info.pv.length > 0) {
      this.latestLines.set(info.multipv, info);
    }
  }

  snapshot(): AnalysisUpdateMessage {
    const lines = [...this.latestLines.values()]
      .sort((left, right) => left.multipv - right.multipv)
      .map((line) => toAnalysisLine(this.fen, line));

    const message: AnalysisUpdateMessage = {
      type: 'analysis_update',
      fen: this.fen,
      maxDepth: this.maxDepth,
      elapsedMs: Date.now() - this.startedAtMs,
      lines,
      debug: {
        lineCount: lines.length
      }
    };

    if (this.nodes !== undefined) {
      message.nodes = this.nodes;
    }

    if (this.nps !== undefined) {
      message.nps = this.nps;
    }

    return message;
  }
}

function toAnalysisLine(fen: string, info: ParsedInfoLine): AnalysisLine {
  return {
    multipv: info.multipv,
    depth: info.depth ?? 0,
    scoreCp: info.scoreCp,
    mate: info.mate,
    pv: info.pv,
    pvCn: pvToChineseMoves(fen, info.pv),
    arrows: firstMoveArrows(info),
    raw: info.raw
  };
}

function firstMoveArrows(info: ParsedInfoLine): AnalysisArrow[] {
  const firstMove = info.pv[0];

  if (firstMove === undefined || !/^[a-i][0-9][a-i][0-9]$/.test(firstMove)) {
    return [];
  }

  return [
    {
      from: firstMove.slice(0, 2),
      to: firstMove.slice(2, 4),
      rank: info.multipv
    }
  ];
}
