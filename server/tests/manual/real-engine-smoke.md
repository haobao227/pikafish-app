# Real Engine Smoke Test

Use this manual smoke test only after you have a Pikafish executable and the matching
`pikafish.nnue` file available locally. Do not commit the executable, NNUE file, or any real
access key.

## Setup

1. From the repository root, copy the server environment template:

   ```powershell
   Copy-Item server/.env.example server/.env
   ```

   In Git Bash, `cp server/.env.example server/.env` is also fine.

2. Edit `server/.env` and set these values with local-only placeholders replaced:

   ```env
   ACCESS_KEY=<local-smoke-test-key>
   PIKAFISH_BIN=<absolute-path-to-pikafish-executable>
   PIKAFISH_WORKDIR=<directory-containing-pikafish-files>
   PIKAFISH_EVALFILE=<absolute-path-to-pikafish.nnue>
   ```

   Keep `PIKAFISH_WORKDIR` pointed at the directory the engine should run from. If the engine
   expects the NNUE file beside the executable, put `pikafish.nnue` there and point
   `PIKAFISH_EVALFILE` at that file.

3. Start the server:

   ```sh
   cd server
   npm install
   npm run dev
   ```

   Leave the server running. The default WebSocket endpoint is `ws://localhost:8787`.

## WebSocket Probe

Connect with any WebSocket client, then send `hello` first:

```json
{"type":"hello","accessKey":"<local-smoke-test-key>"}
```

Expected response:

```json
{"type":"analysis_state","active":false}
```

Start analysis with a legal Xiangqi FEN:

```json
{"type":"start_analysis","fen":"rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w","multipv":3}
```

Expected responses:

- An `analysis_state` message showing analysis is active. Current server messages use
  `"active": true`; older probes may describe this as `active/analyzing`.
- Repeated `analysis_update` messages while the engine searches.
- At least one `analysis_update.lines[]` entry has a non-empty `pv` array.
- `pvCn` may initially match the UCI fallback move text; this is acceptable for the smoke test.

Stop the probe by closing the WebSocket client or sending:

```json
{"type":"stop_analysis"}
```

## Pass Criteria

The smoke test passes when the real engine process starts, the WebSocket authorizes with the
local `ACCESS_KEY`, analysis becomes active, and streamed updates include at least one principal
variation.
