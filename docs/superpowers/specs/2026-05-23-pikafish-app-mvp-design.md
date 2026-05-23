# Pikafish Mobile Analysis App MVP Design

Date: 2026-05-23
Status: Approved for implementation planning
Project root: `D:\js\pikafish_app`

## 1. Goal

Build a vertical-slice MVP for a cross-platform Xiangqi analysis app, validated first on Android.
The MVP must prove the core loop:

1. Android user opens or edits a position.
2. App connects to a test server with a fixed access key.
3. Server starts a provided Pikafish executable and talks to it through UCI.
4. Server aggregates live engine output and streams analysis updates to the app.
5. App renders candidate moves, Chinese move text, scores, depth, nps, elapsed time, and board arrows.

The first version should prioritize a working end-to-end chain over polished UI, paid accounts, or production operations.

## 2. Non-Goals

- No account system, payment system, or cloud position sync in the MVP.
- No complex engine cluster, queueing, or autoscaling in the MVP.
- No engine source modification required for the first version.
- No requirement to compile Pikafish from source in the first version.
- No custom generated board or piece art. UI assets will be provided externally.
- No full advanced teaching/explanation UI in the MVP, although the protocol should leave room for `ExplainMode`.

## 3. Licensing Note

Pikafish is GPLv3. The MVP uses a provided executable and NNUE file as external runtime assets, but the project should still track the exact engine package, license file, source provenance, and NNUE provenance used on the test server. If the app, server bundle, or engine package is later distributed to others, the release process must include the required license and source-code availability obligations for the engine package.

## 4. Major Decisions

- Mobile stack: Flutter, validated first on Android real device.
- Server stack: Node.js + TypeScript.
- Project location: a new independent project at `D:\js\pikafish_app`.
- Engine integration: use provided Pikafish executable and NNUE file as external runtime assets.
- First deployment target: one existing test server.
- App style: a modernized traditional analysis UI, keeping the board and live analysis visible.
- Analysis mode: mixed mode. User manually turns analysis on/off; while on, moves or position edits automatically restart analysis.
- Position editing: MVP supports lightweight editing and FEN paste; final product should grow toward a full piece-box editor.
- Analysis lines: support MultiPV 1/2/3, defaulting to multi-candidate analysis.
- Move display: Chinese move text first, with UCI debug fields retained.
- Resource model: MVP uses one Pikafish process per active analysis session, behind an `EnginePool` / `EngineLease` boundary for future pooling.

## 5. Repository Layout

Initial project layout:

```text
D:\js\pikafish_app
  apps/
    mobile/                 # Future Flutter app
  server/                   # Future Node.js TypeScript service
  assets/                   # Provided board/piece assets can be staged here
  docs/
    superpowers/
      specs/
        2026-05-23-pikafish-app-mvp-design.md
```

The project will later receive its own `.git` metadata and `AGENTS.md`.

## 6. Overall Architecture

The MVP has four boundaries:

### Flutter Android App

Responsible for:

- Board UI and gestures.
- Legal move handling in play mode.
- Lightweight edit mode.
- FEN paste and FEN generation.
- Local position storage.
- WebSocket connection to the server.
- Rendering live analysis status, candidate lines, Chinese move text, UCI debug fields, and arrows.

### Node.js TypeScript Server

Responsible for:

- WebSocket API.
- Fixed access key validation.
- Position and message validation.
- Analysis session state.
- Starting/stopping Pikafish processes.
- UCI command exchange.
- Parsing and aggregating engine output.
- Streaming throttled `analysis_update` messages to the app.

### Pikafish UCI Process

Provided by the user as an executable file plus NNUE weight file.

The server will start the executable with a configured working directory, then issue standard UCI commands such as:

```text
uci
setoption name Threads value 1
setoption name Hash value 64
setoption name EvalFile value <path-to-pikafish.nnue>
setoption name MultiPV value 3
isready
position fen <fen>
go infinite
```

The server parses `info ...` and `bestmove ...` output. If `ExplainMode` is enabled and the engine emits `info string explain {...}`, the server may parse and retain it as optional debug/explanation data.

### App Local Storage

Responsible for:

- Server URL.
- Fixed access key.
- Preferred MultiPV line count.
- Recently used FEN positions.
- Favorite positions.

The server does not store user positions in the MVP.

## 7. Flutter App Design

### Main UI

The first screen is the usable analysis screen, not a landing page.

Layout:

- Top toolbar: menu, new/open position, side indicator, edit/search controls, undo/redo, settings.
- Board area: provided board image and piece images, with selected-piece mask and analysis arrows.
- Status strip: depth, score, elapsed time, nps, active line count.
- Bottom panel: tabs for analysis, edit, history, and settings.
- Analysis list: 1 to 3 candidate lines, each showing score, depth, and Chinese principal variation.

### Board Module

Responsibilities:

- Maintain a 9x10 board state.
- Convert between internal board state and Xiangqi FEN.
- Convert UCI squares and moves to board coordinates.
- Track selected square and selected piece.
- Support play mode and edit mode.

Play mode:

- Strict legal move validation.
- User cannot make illegal Xiangqi moves.

Edit mode:

- User can move or delete pieces freely.
- MVP supports lightweight editing and FEN paste.
- Full piece-box placement UI is a future extension.

Before starting analysis, the app performs basic position validation:

- FEN is parseable.
- Side to move is valid.
- Exactly one red king and one black king exist.
- Piece counts do not exceed normal limits.
- Kings do not directly face each other.

The MVP does not need to prove that a position is reachable from a legal game.

### Analysis Module

Responsibilities:

- Manage WebSocket connection.
- Track analysis enabled/disabled state.
- Track MultiPV line count: 1, 2, or 3.
- Send `start_analysis`, `update_position`, and `stop_analysis`.
- Cache latest `analysis_update`.
- Restart analysis when position changes while analysis is enabled.
- Surface connection and engine errors to the UI.

### Asset Integration

Board and piece UI assets will be provided by the user.

Expected naming can follow the provided examples:

- Board: `board`
- Selection masks: `mask`, `mask2`
- Red pieces: `ra`, `rb`, `rc`, `rk`, `rn`, `rp`, `rr`
- Black pieces: `ba`, `bb`, `bc`, `bk`, `bn`, `bp`, `br`

Flutter should treat these as replaceable assets and maintain a clear piece-code-to-asset mapping.

## 8. Server Design

### Realtime Gateway

Responsibilities:

- Accept WebSocket connections.
- Validate fixed access key during `hello`.
- Reject invalid clients before starting any engine process.
- Validate incoming message schemas.
- Clean up engine sessions when a connection closes.

### Analysis Session Manager

Responsibilities:

- Maintain current FEN, analysis state, MultiPV count, and optional explain setting per connection.
- Start analysis for a valid FEN.
- Stop old search and start new search when the position changes while analysis is enabled.
- Release engine leases when analysis stops or the socket closes.

### EnginePool / EngineLease

MVP behavior:

- One active analysis session gets one Pikafish process.

Future behavior:

- Replace the implementation with a real pool, queue, limiter, or Go-based engine scheduler without changing the app protocol.

### UCI Adapter

Responsibilities:

- Spawn the configured Pikafish executable.
- Set working directory.
- Apply engine options: `Threads`, `Hash`, `EvalFile`, `MultiPV`, optional `ExplainMode`.
- Write UCI commands to stdin.
- Parse stdout.
- Detect engine startup failures, process exit, and timeout.

The server should not depend on source compilation. It should rely on:

```env
PIKAFISH_BIN=/opt/pikafish/pikafish-avx2
PIKAFISH_WORKDIR=/opt/pikafish
PIKAFISH_EVALFILE=/opt/pikafish/pikafish.nnue
ACCESS_KEY=your-test-key
ENGINE_THREADS=1
ENGINE_HASH_MB=64
ANALYSIS_UPDATE_MS=300
```

### Analysis Aggregator

Pikafish can emit many `info` lines. The app should not receive every raw line.

The aggregator should:

- Maintain the latest line per `multipv`.
- Push `analysis_update` every 200-500ms, configurable.
- Include the current best available depth, elapsed time, nodes, nps, and line list.
- Preserve raw UCI fields for debugging.
- Prefer Chinese move text where available.
- Fall back to UCI text if Chinese conversion is incomplete.

## 9. WebSocket Protocol

All messages are JSON.

### App to Server

`hello`

```json
{
  "type": "hello",
  "accessKey": "test-key",
  "clientVersion": "0.1.0",
  "deviceId": "optional-local-device-id"
}
```

`start_analysis`

```json
{
  "type": "start_analysis",
  "fen": "rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w",
  "multipv": 3,
  "explainMode": false
}
```

`update_position`

```json
{
  "type": "update_position",
  "fen": "...",
  "reason": "move"
}
```

`stop_analysis`

```json
{
  "type": "stop_analysis"
}
```

### Server to App

`analysis_state`

```json
{
  "type": "analysis_state",
  "state": "analyzing",
  "fen": "..."
}
```

`analysis_update`

```json
{
  "type": "analysis_update",
  "fen": "...",
  "depth": 29,
  "elapsedMs": 6100,
  "nodes": 301748000,
  "nps": 49686000,
  "lines": [
    {
      "multipv": 1,
      "depth": 29,
      "scoreCp": 89,
      "mate": null,
      "pv": ["h2e2", "h9g7"],
      "pvCn": ["炮二平五", "马8进7"],
      "arrows": [
        { "from": "h2", "to": "e2", "rank": 1 }
      ],
      "raw": "info depth 29 multipv 1 score cp 89 pv h2e2 h9g7"
    }
  ],
  "debug": {
    "engine": "pikafish",
    "multipv": 3
  }
}
```

`analysis_error`

```json
{
  "type": "analysis_error",
  "code": "invalid_fen",
  "message": "Position is not valid for analysis."
}
```

## 10. Core Data Models

### PositionState

- `fen`: canonical current position snapshot.
- `pieces`: internal 9x10 piece array.
- `sideToMove`: red or black.
- `mode`: `play` or `edit`.
- `selectedSquare`: currently selected board square.
- `validation`: latest basic validation result.

### AnalysisState

- `enabled`: whether analysis mode is on.
- `connection`: `disconnected`, `connecting`, `ready`, `analyzing`, or `error`.
- `multipv`: 1, 2, or 3.
- `summary`: depth, score, elapsed time, nodes, nps.
- `lines`: candidate `MoveLine` values.
- `debug`: raw UCI and optional ExplainMode data.

### MoveLine

- `multipv`: candidate rank.
- `scoreCp`: centipawn-style score from the current side's perspective.
- `mate`: mate score if present.
- `depth`: search depth.
- `pv`: UCI move list.
- `pvCn`: Chinese move list.
- `arrows`: rendered board arrows.
- `raw`: raw UCI line for debugging.

## 11. Error Handling

Access key errors:

- Reject the connection or close after failed `hello`.
- Do not start an engine process.

FEN errors:

- App validates first.
- Server validates again.
- Return `analysis_error` if invalid.

Engine startup errors:

- Check executable path, working directory, permissions, and NNUE path.
- Return `analysis_error`.
- Log enough context for diagnosis, excluding the access key.

Frequent position changes:

- Serialize engine commands.
- Use `stop -> position -> go` for each active position change.
- Avoid overlapping searches for the same session.

Unexpected engine exit:

- Mark session as errored.
- Release the engine lease.
- Tell the app to show a reconnect/retry state.

## 12. Resource Limits

MVP defaults should be conservative:

- `ENGINE_THREADS=1`
- `ENGINE_HASH_MB=64`
- `ANALYSIS_UPDATE_MS=300`
- Configurable max analysis duration.
- Configurable max depth.
- Configurable idle timeout.
- Process cleanup on WebSocket close.

These defaults protect the test server while still validating real-time behavior.

## 13. Testing and Deployment Validation

### Local Server Smoke Test

- Start Node server with provided executable path and NNUE path.
- Connect with a small WebSocket test client.
- Send `hello`.
- Send `start_analysis` for the default starting position.
- Confirm `analysis_update` includes depth, score, nps, and PV.

### Test Server Validation

- Copy provided Pikafish executable and `pikafish.nnue` to the server.
- Configure environment variables.
- Start the Node service.
- Confirm the Android device can connect over the public network.
- Confirm invalid access key is rejected.

### Android End-to-End Validation

The MVP is accepted when an Android real device can:

1. Connect to the test server.
2. Open the default position.
3. Paste a FEN.
4. Make a legal move.
5. Do a lightweight edit and validate the position before analysis.
6. Start analysis.
7. See 1-3 candidate lines with Chinese move text and UCI debug data.
8. See candidate arrows on the board.
9. Change the position while analysis is enabled and see analysis restart.
10. Stop analysis.
11. Save and reopen local positions.

## 14. Future Extensions

- Full piece-box editor like the provided reference screenshot.
- Account system and user tokens.
- Paid tiers or rate limits.
- Engine pooling and queueing.
- Go-based engine scheduler.
- Cloud position sync.
- ExplainMode teaching UI.
- Opening book integration.
- Trend chart and analysis history.
- iOS packaging and TestFlight workflow.

## 15. Open Implementation Notes

- Confirm final server OS and executable names before writing deployment scripts.
- Confirm whether the provided Pikafish executables are Linux, Windows, or both.
- Confirm the exact NNUE loading behavior of the provided executable package.
- Confirm final board asset dimensions and transparent background behavior.
- Decide whether Chinese move conversion is performed server-side, app-side, or initially mixed.
