# Online Record Subscription App Entry Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build the App-side online record subscription entry so users can browse mock online categories, choose a record, download its PFC payload, and save it into local `已保存` records.

**Architecture:** Add a small online-record data boundary under `features/game_record` with metadata models, a repository interface, and a mock repository. Extend local records with optional subscription source metadata so repeated downloads can overwrite the same local saved record. Add a modal browser UI and wire it into the existing toolbar menu without touching server code.

**Tech Stack:** Flutter, Dart, ChangeNotifier, existing `GameRecordController`, existing file-backed `GameRecordRepository`, existing `PfcCodec`, widget tests with `flutter_test`.

---

## File Structure

- Modify: `apps/mobile/lib/features/game_record/domain/game_record.dart`
  - Add optional subscription source metadata.
- Modify: `apps/mobile/lib/features/game_record/data/pfc_codec.dart`
  - Encode/decode subscription metadata as optional unknown-safe fields.
- Modify: `apps/mobile/lib/features/game_record/data/game_record_repository.dart`
  - Add save method that overwrites saved records by `remoteRecordId`.
- Modify: `apps/mobile/lib/features/game_record/application/game_record_controller.dart`
  - Add method to save a downloaded subscription record into `已保存`.
- Create: `apps/mobile/lib/features/game_record/domain/online_record.dart`
  - Define category and record metadata models.
- Create: `apps/mobile/lib/features/game_record/data/online_record_repository.dart`
  - Define repository interface and mock data implementation.
- Create: `apps/mobile/lib/features/game_record/presentation/online_record_subscription_dialog.dart`
  - Show category list, record list, selection, info, download/cancel actions.
- Modify: `apps/mobile/lib/features/analysis/presentation/analysis_toolbar.dart`
  - Add `onlineSubscriptions` menu action and visible menu item below `重新开始`.
- Modify: `apps/mobile/lib/app/pikafish_app.dart`
  - Inject/use online repository and handle online subscription dialog download.
- Test: `apps/mobile/test/game_record/pfc_codec_test.dart`
- Test: `apps/mobile/test/game_record/game_record_repository_test.dart`
- Test: `apps/mobile/test/game_record/game_record_controller_test.dart`
- Test: `apps/mobile/test/game_record/online_record_repository_test.dart`
- Test: `apps/mobile/test/game_record/online_record_subscription_dialog_test.dart`
- Test: `apps/mobile/test/game_record/game_record_app_integration_test.dart`
- Modify: `plan.md`
  - Record unfinished future online-subscription extensions.

## Task 1: Subscription Metadata in PFC

- [ ] **Step 1: Write failing PFC metadata test**

Add a test to `apps/mobile/test/game_record/pfc_codec_test.dart` that creates a record with subscription metadata, encodes it, decodes it, and expects the metadata to survive.

- [ ] **Step 2: Run the test and verify RED**

Run:

```powershell
flutter test test/game_record/pfc_codec_test.dart
```

Expected: FAIL because `GameRecord.copyWith` does not accept subscription metadata yet.

- [ ] **Step 3: Add metadata fields**

Add optional fields to `GameRecord`: `source`, `remoteRecordId`, `remoteCategoryId`, `remoteVersion`, `remoteChecksum`, and `downloadedAt`. Update constructor and `copyWith`.

- [ ] **Step 4: Encode/decode metadata**

Update `PfcCodec.encode` and `PfcCodec.decode` to preserve those fields. Keep all fields optional so older local PFC files still decode.

- [ ] **Step 5: Run GREEN**

Run:

```powershell
flutter test test/game_record/pfc_codec_test.dart
```

Expected: PASS.

## Task 2: Save Downloaded Records With Overwrite

- [ ] **Step 1: Write failing repository test**

Add a test to `apps/mobile/test/game_record/game_record_repository_test.dart` that saves two records with the same `remoteRecordId` using the new download-save method and expects only one saved record with the newer title/version.

- [ ] **Step 2: Run RED**

Run:

```powershell
flutter test test/game_record/game_record_repository_test.dart
```

Expected: FAIL because the repository method does not exist.

- [ ] **Step 3: Implement repository overwrite**

Add `saveDownloadedSubscription(GameRecord record)` to `GameRecordRepository`. It should inspect saved records, reuse the existing local `id` when `remoteRecordId` matches, and write the new record into `RecordCollection.saved`.

- [ ] **Step 4: Add controller wrapper**

Add `saveDownloadedSubscription(GameRecord record)` to `GameRecordController`, reload collections, and notify listeners.

- [ ] **Step 5: Run GREEN**

Run:

```powershell
flutter test test/game_record/game_record_repository_test.dart test/game_record/game_record_controller_test.dart
```

Expected: PASS.

## Task 3: Online Record Repository Boundary

- [ ] **Step 1: Write failing online repository test**

Create `apps/mobile/test/game_record/online_record_repository_test.dart` that verifies the mock repository returns at least one unlocked category, records for that category, and a PFC record with `source == "subscription"`.

- [ ] **Step 2: Run RED**

Run:

```powershell
flutter test test/game_record/online_record_repository_test.dart
```

Expected: FAIL because the online repository files do not exist.

- [ ] **Step 3: Add models and mock repository**

Create `OnlineRecordCategory`, `OnlineRecordSummary`, `OnlineRecordRepository`, and `MockOnlineRecordRepository`. The mock repository should return first-version data with Chinese titles matching the user's folder-style workflow.

- [ ] **Step 4: Run GREEN**

Run:

```powershell
flutter test test/game_record/online_record_repository_test.dart
```

Expected: PASS.

## Task 4: Online Subscription Modal UI

- [ ] **Step 1: Write failing dialog tests**

Create `apps/mobile/test/game_record/online_record_subscription_dialog_test.dart` with widget tests for:

- category dialog shows categories and only `取消`;
- tapping a category shows record rows and `下载 / 信息 / 取消`;
- pressing `下载` without selection shows `请选择棋谱`;
- selecting a record and pressing `下载` returns the selected record.

- [ ] **Step 2: Run RED**

Run:

```powershell
flutter test test/game_record/online_record_subscription_dialog_test.dart
```

Expected: FAIL because the dialog does not exist.

- [ ] **Step 3: Implement dialog**

Create a focused `OnlineRecordSubscriptionDialog` stateful widget that loads categories, navigates one level into records, supports a `..` row, selection highlight, info dialog, cancel, and download.

- [ ] **Step 4: Run GREEN**

Run:

```powershell
flutter test test/game_record/online_record_subscription_dialog_test.dart
```

Expected: PASS.

## Task 5: App Menu Integration

- [ ] **Step 1: Write failing integration test**

Extend `apps/mobile/test/game_record/game_record_app_integration_test.dart` to verify the main menu exposes `线上订阅` below `重新开始`, opening it shows categories, downloading a selected record saves it into `controller.state.savedRecords`, and the current board record remains unchanged.

- [ ] **Step 2: Run RED**

Run:

```powershell
flutter test test/game_record/game_record_app_integration_test.dart
```

Expected: FAIL because the action and app wiring do not exist.

- [ ] **Step 3: Wire toolbar action**

Add `onlineSubscriptions` to `AnalysisToolbarMenuAction` and add a `MenuItemButton` below `重新开始`.

- [ ] **Step 4: Wire app handler**

Add optional `OnlineRecordRepository` injection to `PikafishApp`, default it to `MockOnlineRecordRepository`, open the dialog from the menu, download the selected record, save it through `GameRecordController.saveDownloadedSubscription`, and show `棋谱已保存`.

- [ ] **Step 5: Run GREEN**

Run:

```powershell
flutter test test/game_record/game_record_app_integration_test.dart
```

Expected: PASS.

## Task 6: Plan Markdown and Verification

- [ ] **Step 1: Update `plan.md`**

Add the unfinished future extensions from the design doc under `未完成`: Web backend category management, CBF-to-PFC conversion service, online search, multi-level categories, batch download, download-and-open, version update reminders, paid permission checks, and user subscription sync.

- [ ] **Step 2: Run focused tests**

Run:

```powershell
flutter test test/game_record
```

Expected: PASS.

- [ ] **Step 3: Run analysis**

Run:

```powershell
flutter analyze
```

Expected: No issues.

- [ ] **Step 4: Run encoding scan**

Run:

```powershell
rg -n "\x{FFFD}" apps/mobile/lib apps/mobile/test docs plan.md
```

Expected: no new replacement characters.

- [ ] **Step 5: Commit**

Commit all App, test, docs, and plan changes with:

```powershell
git add apps/mobile docs/superpowers/plans/2026-06-13-online-record-subscription-app-entry-implementation.md plan.md
git commit -m "Add online record subscription entry"
```

## Self-Review

- Spec coverage: menu entry, category modal, record modal, selected download, save only, duplicate overwrite, permission/version fields, mock App-side entry, and unfinished extensions are covered.
- Scope: the plan intentionally excludes HTTP, admin UI, payment, CBF conversion, search, and multi-level categories.
- TDD: each production change has a failing test step before implementation.
