import { applyUciMoveToFen, parseFenPosition, writeFenPosition } from '../../xiangqi/xiangqiPosition.js';
import { uciToChineseMove } from '../../uci/chineseMoves.js';
import { cbfMoveToUci } from './cbfMove.js';
import type { ParsedCbfRecord } from './cbfTypes.js';

export interface PfcNodeJson {
  id: string;
  parentId: string | null;
  ply: number;
  beforeFen: string | null;
  afterFen: string;
  moveUci: string | null;
  moveText: string;
  comment: string;
  children: string[];
  mainChildId: string | null;
}

export interface PfcRecordJson {
  format: 'pikafish.pfc';
  pfcVersion: 1;
  type: 'xiangqi_game';
  id: string;
  title: string;
  createdAt: string;
  updatedAt: string;
  initialFen: string;
  rootNodeId: string;
  currentNodeId: string;
  source: 'subscription';
  remoteRecordId: string;
  remoteCategoryId: string;
  remoteVersion: number;
  remoteChecksum: string;
  nodes: PfcNodeJson[];
}

export interface ConvertCbfToPfcOptions {
  recordId: string;
  categoryId: string;
  title: string;
  version: number;
  checksum: string;
  now: Date;
}

export function convertCbfToPfc(
  record: ParsedCbfRecord,
  options: ConvertCbfToPfcOptions
): PfcRecordJson {
  const initialFen = writeFenPosition(parseFenPosition(record.initialFen));
  const nodes = new Map<string, PfcNodeJson>();
  const root: PfcNodeJson = {
    id: 'root',
    parentId: null,
    ply: 0,
    beforeFen: null,
    afterFen: initialFen,
    moveUci: null,
    moveText: '开始',
    comment: '',
    children: [],
    mainChildId: null
  };
  nodes.set(root.id, root);

  let currentNodeId = root.id;
  const branchStack: string[] = [];
  let nextNodeNumber = 1;

  record.moves.forEach((move, index) => {
    if (move.value === '00-00') {
      return;
    }

    const parent = nodes.get(currentNodeId);
    if (parent === undefined) {
      throw new Error(`Missing current PFC node: ${currentNodeId}`);
    }

    const nodeId = `n${nextNodeNumber}`;
    nextNodeNumber += 1;

    let moveUci: string;
    let afterFen: string;
    try {
      moveUci = cbfMoveToUci(move.value);
      afterFen = applyUciMoveToFen(parent.afterFen, moveUci);
    } catch (error) {
      const message = error instanceof Error ? error.message : String(error);
      throw new Error(`CBF convert failed moveIndex=${index} value=${move.value}: ${message}`);
    }

    const node: PfcNodeJson = {
      id: nodeId,
      parentId: parent.id,
      ply: parent.ply + 1,
      beforeFen: parent.afterFen,
      afterFen,
      moveUci,
      moveText: uciToChineseMove(parent.afterFen, moveUci),
      comment: move.comment,
      children: [],
      mainChildId: null
    };

    nodes.set(node.id, node);
    parent.children.push(node.id);
    parent.mainChildId ??= node.id;

    if (move.branch) {
      branchStack.push(parent.id);
    }

    if (move.end) {
      currentNodeId = branchStack.pop() ?? node.id;
    } else {
      currentNodeId = node.id;
    }
  });

  const timestamp = options.now.toISOString();
  return {
    format: 'pikafish.pfc',
    pfcVersion: 1,
    type: 'xiangqi_game',
    id: `remote-${options.recordId}`,
    title: options.title,
    createdAt: timestamp,
    updatedAt: timestamp,
    initialFen,
    rootNodeId: root.id,
    currentNodeId: root.id,
    source: 'subscription',
    remoteRecordId: options.recordId,
    remoteCategoryId: options.categoryId,
    remoteVersion: options.version,
    remoteChecksum: options.checksum,
    nodes: [...nodes.values()]
  };
}
