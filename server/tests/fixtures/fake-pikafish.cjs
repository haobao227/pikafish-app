const readline = require('node:readline');

const rl = readline.createInterface({
  input: process.stdin,
  crlfDelay: Infinity
});

let interval = null;
let tick = 0;

function write(line) {
  process.stdout.write(line);
}

function stopSearch() {
  if (interval !== null) {
    clearInterval(interval);
    interval = null;
  }
}

function startSearch() {
  stopSearch();
  tick = 0;

  interval = setInterval(() => {
    tick += 1;
    const depth = tick + 1;
    const nodes = tick * 1000;

    write(`info depth ${depth} multipv 1 score cp ${20 + tick} nodes ${nodes} pv h2e2 h9g7\n`);
    write(`info depth ${depth} multipv 2 score cp ${10 - tick} nodes ${nodes + 100} pv b0c2\n`);
  }, 50);
}

rl.on('line', (line) => {
  if (line === 'uci') {
    write('id name FakePikafish\nuciok\n');
    return;
  }

  if (line === 'isready') {
    write('readyok\n');
    return;
  }

  if (line.startsWith('go')) {
    startSearch();
    return;
  }

  if (line === 'stop') {
    stopSearch();
    write('bestmove h2e2 ponder h9g7\n');
    return;
  }

  if (line === 'quit') {
    stopSearch();
    process.exit(0);
  }
});

process.on('SIGTERM', () => {
  stopSearch();
  process.exit(0);
});
