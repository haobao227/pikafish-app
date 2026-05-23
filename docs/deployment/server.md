# Test Server Deployment

The MVP server uses a provided Pikafish executable and NNUE file.

Required environment variables:

```env
PORT=8787
ACCESS_KEY=replace-with-test-key
PIKAFISH_BIN=/opt/pikafish/pikafish-avx2
PIKAFISH_WORKDIR=/opt/pikafish
PIKAFISH_EVALFILE=/opt/pikafish/pikafish.nnue
ENGINE_THREADS=1
ENGINE_HASH_MB=64
ANALYSIS_UPDATE_MS=300
ANALYSIS_MAX_MS=60000
ANALYSIS_IDLE_MS=120000
```

The server talks to Pikafish through UCI. It does not compile or modify engine source.

Keep the engine package license file and source provenance with the deployed engine package because Pikafish is GPLv3.
