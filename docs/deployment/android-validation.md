# Android MVP Validation

This document is the complete MVP real-device validation checklist. Run the full acceptance checklist only after the corresponding Android UI and server connection features are implemented. The current static Flutter prototype can only be checked for basic rendering and documentation readiness.

## Preconditions

- The Android phone can reach the test server over the active network.
- The server is configured with `ACCESS_KEY`.
- The server has the provided Pikafish executable and NNUE file available.
- The Flutter app is installed on the Android phone.
- When the settings UI is available, configure the test server URL and access key in the app. Before that UI is connected, use development configuration or a debug build configuration for any server-backed test.

## Current Prototype Smoke Checks

- Open the analysis screen.
- Confirm the default Xiangqi starting position is shown.
- Confirm the static analysis panel renders without layout errors.

## Full MVP Acceptance Checklist

- Open the analysis screen.
- Confirm the default Xiangqi starting position is shown.
- Set the server URL and access key in the app.
- Select `MultiPV 1`, start analysis, and confirm updates are received.
- Select `MultiPV 2`, start analysis, and confirm updates are received.
- Select `MultiPV 3`, start analysis, and confirm updates are received.
- Start analysis from the default position.
- Confirm the app receives `analysis_update` messages from the server.
- Confirm the UI displays depth, score, elapsed time, NPS, and candidate lines.
- Confirm candidate moves display in Chinese notation; if the server does not provide Chinese notation yet, UCI fallback is acceptable.
- Confirm the first move arrow is rendered for the top candidate line.
- Stop analysis and confirm updates stop.
- Paste a FEN, restart analysis, and confirm new updates match the pasted position.
- Make a legal move and confirm analysis restarts for the new position.
- Save a local game, close/reopen it, and confirm the saved position is restored.
