const readline = require('node:readline');
const fs = require('node:fs');

const rl = readline.createInterface({
  input: process.stdin,
  crlfDelay: Infinity
});

let interval = null;
let tick = 0;
let uciOkSent = false;
let readyOkSent = false;

const args = new Set(process.argv.slice(2));
const logArg = process.argv.find((arg) => arg.startsWith('--event-log='));
const eventLogPath = logArg?.slice('--event-log='.length);
const strictHandshake = args.has('--strict-handshake');
const withholdReadyOk = args.has('--withhold-readyok');

function logEvent(event) {
  if (eventLogPath) {
    fs.appendFileSync(eventLogPath, `${event}\n`);
  }
}

function write(line) {
  process.stdout.write(line);
}

function fail(message) {
  logEvent(`error:${message}`);
  process.stderr.write(`${message}\n`);
  process.exit(2);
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
  logEvent(`command:${line}`);

  if (line === 'uci') {
    write('id name FakePikafish\n');

    if (strictHandshake) {
      setTimeout(() => {
        uciOkSent = true;
        write('uciok\n');
      }, 50);
      return;
    }

    uciOkSent = true;
    write('uciok\n');
    return;
  }

  if (strictHandshake && !uciOkSent) {
    fail(`received ${line} before uciok`);
    return;
  }

  if (line === 'isready') {
    if (withholdReadyOk) {
      return;
    }

    readyOkSent = true;
    write('readyok\n');
    return;
  }

  if (strictHandshake && !readyOkSent && line.startsWith('go')) {
    fail(`received ${line} before readyok`);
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
    logEvent('quit');
    stopSearch();
    process.exit(0);
  }
});

process.on('SIGTERM', () => {
  logEvent('sigterm');
  stopSearch();
  process.exit(0);
});

process.on('exit', (code) => {
  logEvent(`exit:${code}`);
});
