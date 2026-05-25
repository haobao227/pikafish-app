# Test Server Deployment

The MVP server uses a provided Pikafish executable and NNUE file.

Required environment variables:

```env
PORT=8787
HOST=127.0.0.1
ACCESS_KEY=replace-with-test-key
PIKAFISH_BIN=/opt/pikafish/pikafish-avx2
PIKAFISH_WORKDIR=/opt/pikafish
PIKAFISH_EVALFILE=/opt/pikafish/pikafish.nnue
ENGINE_THREADS=1
ENGINE_HASH_MB=64
ANALYSIS_UPDATE_MS=300
ANALYSIS_MAX_MS=60000
ANALYSIS_IDLE_MS=120000
MAX_WS_CONNECTIONS=32
WS_RATE_LIMIT_MAX_MESSAGES=120
WS_RATE_LIMIT_WINDOW_MS=10000
MAX_ENGINE_PROCESSES=3
MAX_ENGINE_QUEUE=20
ENGINE_QUEUE_TIMEOUT_MS=15000
```

The server talks to Pikafish through UCI. It does not compile or modify engine source.

Set `HOST=127.0.0.1` when the public entrypoint is a reverse proxy such as Nginx or Caddy.

For a 4-core 8 GB test server, start with `MAX_ENGINE_PROCESSES=3`. Extra analysis requests will wait in the engine queue instead of starting unbounded Pikafish processes.

Keep the engine package license file and source provenance with the deployed engine package because Pikafish is GPLv3.

## Local Fake Engine Test

Run the websocket-to-UCI end-to-end test from `server/`:

```sh
npm test -- tests/e2e/fakeEngineWebsocket.test.ts
```

This test launches the checked-in fake UCI fixture with Node, so it does not require a real Pikafish binary or engine package.

## Android Validation

After the test server passes a real-engine smoke test with the provided Pikafish executable and NNUE file, run the Android MVP real-device validation checklist in [android-validation.md](android-validation.md). This checklist includes future MVP acceptance items; do not mark mobile validation complete until those features are implemented and tested on a physical Android device.
