# Android MVP Validation

Use this checklist for real Android device validation after the test server has passed a real-engine smoke test.

## Preconditions

- The Android phone can reach the test server over the active network.
- The server is configured with `ACCESS_KEY`.
- The server has the provided Pikafish executable and NNUE file available.
- The Flutter app is installed on the Android phone.
- The Flutter app is configured with the test server URL and access key.

## Checklist

- Open the analysis screen.
- Confirm the default Xiangqi starting position is shown.
- Set the server URL and access key in the app.
- Select `MultiPV 1`, start analysis, and confirm updates are received.
- Select `MultiPV 2`, start analysis, and confirm updates are received.
- Select `MultiPV 3`, start analysis, and confirm updates are received.
- Start analysis from the default position.
- Confirm the app receives `analysis_update` messages from the server.
- Confirm the UI displays depth, score, elapsed time, NPS, and candidate lines.
- Confirm candidate moves display in Chinese notation, or fall back to UCI notation when Chinese notation is unavailable.
- Confirm the first move arrow is rendered for the top candidate line.
- Stop analysis and confirm updates stop.
- Paste a FEN, restart analysis, and confirm new updates match the pasted position.
- Make a legal move and confirm analysis restarts for the new position.
- Save a local game, close/reopen it, and confirm the saved position is restored.
