export interface ParsedCbfRecord {
  name: string;
  initialFen: string;
  dateCreated: string | null;
  dateModified: string | null;
  ecco: string | null;
  moves: ParsedCbfMove[];
}

export interface ParsedCbfMove {
  value: string;
  branch: boolean;
  end: boolean;
  comment: string;
}
