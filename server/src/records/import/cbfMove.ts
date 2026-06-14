export function cbfMoveToUci(value: string): string {
  const match = /^([0-8])([0-9])-([0-8])([0-9])$/.exec(value);
  if (match === null) {
    throw new Error(`Invalid CBF move value: ${value}`);
  }

  const [, fromXText, fromYText, toXText, toYText] = match;
  const fromX = Number.parseInt(fromXText!, 10);
  const fromY = Number.parseInt(fromYText!, 10);
  const toX = Number.parseInt(toXText!, 10);
  const toY = Number.parseInt(toYText!, 10);

  if (fromY > 9 || toY > 9) {
    throw new Error(`Invalid CBF move value: ${value}`);
  }

  return `${fileName(fromX)}${9 - fromY}${fileName(toX)}${9 - toY}`;
}

function fileName(file: number): string {
  return String.fromCharCode(97 + file);
}
