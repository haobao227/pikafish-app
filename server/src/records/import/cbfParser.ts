import { XMLParser } from 'fast-xml-parser';

import type { ParsedCbfMove, ParsedCbfRecord } from './cbfTypes.js';

const parser = new XMLParser({
  attributeNamePrefix: '',
  cdataPropName: '#cdata',
  ignoreAttributes: false,
  parseAttributeValue: false,
  parseTagValue: false,
  textNodeName: '#text',
  trimValues: true
});

export function parseCbf(rawXml: string, fileName: string): ParsedCbfRecord {
  const parsed = parser.parse(rawXml);
  const root = objectValue(parsed)?.ChineseChessRecord;
  const rootObject = objectValue(root);
  if (rootObject === null) {
    throw new Error(`${fileName}: CBF root ChineseChessRecord is missing`);
  }

  const head = objectValue(rootObject.Head) ?? {};
  const moveList = objectValue(rootObject.MoveList) ?? {};
  const initialFen = stringField(head, 'FEN');
  if (initialFen === null || initialFen.length === 0) {
    throw new Error(`${fileName}: CBF missing Head/FEN`);
  }

  return {
    name: stringField(head, 'Name') ?? '',
    initialFen,
    dateCreated: nullableStringField(head, 'DateCreated'),
    dateModified: nullableStringField(head, 'DateModified'),
    ecco: nullableStringField(head, 'ECCO'),
    moves: normalizeArray(moveList.Move).map((move, index) => parseMove(move, fileName, index))
  };
}

function parseMove(value: unknown, fileName: string, index: number): ParsedCbfMove {
  const move = objectValue(value);
  if (move === null) {
    throw new Error(`${fileName}: CBF Move at index ${index} must be an object`);
  }

  const moveValue = stringField(move, 'value');
  if (moveValue === null || moveValue.length === 0) {
    throw new Error(`${fileName}: CBF Move at index ${index} missing value`);
  }

  return {
    value: moveValue,
    branch: flagField(move, 'branch'),
    end: flagField(move, 'end'),
    comment: commentField(move)
  };
}

function commentField(move: Record<string, unknown>): string {
  const cdata = stringField(move, '#cdata');
  if (cdata !== null) {
    return cdata;
  }

  return stringField(move, '#text') ?? '';
}

function flagField(object: Record<string, unknown>, key: string): boolean {
  const value = stringField(object, key);
  return value === '1' || value?.toLowerCase() === 'true';
}

function nullableStringField(object: Record<string, unknown>, key: string): string | null {
  const value = stringField(object, key);
  return value !== null && value.length > 0 ? value : null;
}

function stringField(object: Record<string, unknown>, key: string): string | null {
  const value = object[key];
  if (typeof value === 'string') {
    return value.trim();
  }
  if (typeof value === 'number' || typeof value === 'boolean') {
    return String(value);
  }
  if (value === null || value === undefined) {
    return null;
  }

  return null;
}

function objectValue(value: unknown): Record<string, unknown> | null {
  if (typeof value === 'object' && value !== null && !Array.isArray(value)) {
    return value as Record<string, unknown>;
  }
  return null;
}

function normalizeArray(value: unknown): unknown[] {
  if (value === undefined || value === null) {
    return [];
  }
  return Array.isArray(value) ? value : [value];
}
