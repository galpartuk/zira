# Results Without the Host's Phone: Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Agreed results reach every player within seconds even when the host's phone is locked (A), and the host's Android app keeps recording results and joins in the background during an event (B).

**Architecture:** A is a pure engine overlay (`withAgreedResults`) that player phones apply to their read-only view, from claims they can already read. B is an Android foreground service (`flutter_foreground_task`) started/stopped by a small controller that watches the host's tournaments; the existing `HostSync` keeps running because the process stays alive.

**Tech Stack:** Flutter 3.44 / Dart, cloud_firestore, flutter_foreground_task 11.0.3 (Android only).

**Spec:** `docs/superpowers/specs/2026-12-17-results-without-host-design.md`

## Global Constraints

- Engine code (`lib/engine/`) stays pure Dart with no user-visible text; strings go in `lib/l10n.dart` (en + he).
- Players never write the tournament doc; the overlay changes only the in-memory view.
- The overlay fills only empty results of the current published round; a host value (incl. `by == 'x'`, host-cleared) always wins.
- B is Android-only: no-op on web (`kIsWeb`) and when no hosted event is started and unfinished.
- Service type `dataSync`; ongoing, low-priority, silent notification; tap opens the app.
- Every APK: bump `version:` in pubspec and `appVersion` in `lib/version.dart`; `flutter build apk --release --split-per-abi`; copies in `releases/`.
- Low-RAM PC: run analyze, tests and builds as separate commands; `flutter test --concurrency=2`.

## Review Focus

1. Host clears a result (`by == 'x'`) that both players had agreed: players must not see it come back from the overlay.
2. Host records a different result than the players' claims: everyone sees the host's value.
3. A new round is published while old-round claims exist: the overlay must ignore matches outside the current round.
4. Single claim against a guest (`Confirmed` with one claim): overlay applies it (it counts), marked as awaiting host.
5. Notification permission refused, or the app runs on web: the event works exactly as today, no crash.

---

### Task 1: Engine overlay `withAgreedResults`

**Files:**
- Modify: `lib/engine/online.dart`
- Test: `test/online_test.dart`

**Interfaces:**
- Produces: `Tournament withAgreedResults(Tournament t, Iterable<Claim> claims)` — returns `t` itself when nothing applies, else a deep copy (`Tournament.fromJson(t.toJson())`) where qualifying matches get `result = confirmed.result` and `by = agreedBy` (`const agreedBy = 'agreed'`, exported).

- [ ] **Step 1: Write the failing tests** in `test/online_test.dart`, group `'withAgreedResults'`:
  - `'two equal claims fill the result, marked agreed'`: expect `m.result` equal to the claim and `m.by == agreedBy`; the original `t` unchanged (`t.rounds.last.matches.first.result == null`).
  - `'host-cleared match stays empty'` (`by = 'x'`) → result stays null.
  - `'existing host result wins'`: host result 2-0, claims say 0-2 → still 2-0, `by` unchanged.
  - `'only the current published round'`: claims for a round-1 match while round 2 is current → round-1 match untouched; unpublished current round → nothing applied.
  - `'single claim vs guest applies'` → result set, `by == agreedBy`.
  - `'nothing to apply returns the same instance'` → `identical(out, t)`.
- [ ] **Step 2: Run** `flutter test test/online_test.dart` — expect FAIL (`withAgreedResults` undefined).
- [ ] **Step 3: Implement** in `lib/engine/online.dart`, reusing `resolveClaims`; skip byes, matches with a result, and `by == 'x'`.
- [ ] **Step 4: Run** `flutter test test/online_test.dart` — PASS.
- [ ] **Step 5: Commit** `engine: withAgreedResults overlay`.

### Task 2: Players see agreed results (A)

**Files:**
- Modify: `lib/state/player_session.dart`, `lib/screens/player_tournament_screen.dart`, `lib/widgets/my_match_card.dart` (`provenanceText`), `lib/l10n.dart`
- Test: `test/player_session_test.dart`, `test/confirmed_claim_test.dart`

**Interfaces:**
- Consumes: `withAgreedResults`, `agreedBy` (Task 1).
- Produces: `Tournament? get view` on `PlayerSession` (overlaid `t`, null when `t` is null); `S.t.awaitingHost` (`'Awaiting the host'` / `'ממתין לרישום אצל ההוסט'`).

- [ ] **Step 1: Failing tests**:
  - `player_session_test.dart` `'view shows an agreed result before the host records it'`: two equal claims written to the fake db → `s.view!.currentRound!.matches.first.result` equals them while `s.t!...result` is null.
  - `confirmed_claim_test.dart` `'pairings mark a result awaiting the host'`: pump the player screen with an overlaid match → finds `S.t.awaitingHost`.
- [ ] **Step 2: Run** both files — FAIL.
- [ ] **Step 3: Implement**: `view` memoised per (t, claims) change; `_PlayerView` uses `s.view` everywhere it used `s.t`; `provenanceText` returns `S.t.awaitingHost` for `by == agreedBy`; `_PairingCard` shows `S.t.awaitingHost` (12px, `Z.muted`) under the score when `m.by == agreedBy`.
- [ ] **Step 4: Run** both files, then the full suite `flutter test --concurrency=2` — PASS.
- [ ] **Step 5: Commit** `players see agreed results before the host records them`.

### Task 3: Background controller (B, platform-free part)

**Files:**
- Create: `lib/state/host_background.dart`
- Modify: `lib/engine/online.dart`, `lib/l10n.dart`
- Test: `test/host_background_test.dart`

**Interfaces:**
- Produces:
  - `Tournament? runningEvent(Iterable<Tournament> hosted)` in `online.dart`: first tournament with `started && !finished` (most recent by `createdMs` if several).
  - `abstract class BackgroundRunner { Future<void> start(String title, String text); Future<void> update(String title, String text); Future<void> stop(); }`
  - `class HostBackground` (`lib/state/host_background.dart`): `HostBackground(AppState app, BackgroundRunner runner)`; listens to `app`; calls `start` when `runningEvent` becomes non-null, `update` when its name changes, `stop` when null; `dispose()` stops and unlistens.
  - Strings: `S.t.bgTitle(String name)` = `'Duel Network is running $name'` / `'Duel Network מריץ את $name'`; `S.t.bgText` = `'Results and joins update in the background'` / `'תוצאות והצטרפויות מתעדכנות ברקע'`.

- [ ] **Step 1: Failing tests** with a `FakeRunner` recording calls:
  - `'starts when an event starts, stops when it finishes'` → calls `[start, stop]`.
  - `'no event, nothing runs'` → no calls.
  - `'unstarted or finished events do not count'` (`runningEvent`) → null.
  - `'dispose stops a running service'`.
- [ ] **Step 2: Run** `flutter test test/host_background_test.dart` — FAIL.
- [ ] **Step 3: Implement**; no repeat `start` while already running.
- [ ] **Step 4: Run** — PASS.
- [ ] **Step 5: Commit** `host background controller`.

### Task 4: Android foreground service (B, platform part)

**Files:**
- Modify: `pubspec.yaml` (`flutter_foreground_task: ^11.0.3`), `android/app/src/main/AndroidManifest.xml`, `lib/state/session.dart`
- Create: `lib/cloud/foreground_runner.dart`

**Interfaces:**
- Consumes: `BackgroundRunner`, `HostBackground` (Task 3).
- Produces: `class ForegroundRunner implements BackgroundRunner` (Android: `FlutterForegroundTask.init` once with channel `duel_network_event`, importance low, no sound, `ForegroundTaskOptions(eventAction: ForegroundTaskEventAction.nothing(), allowWakeLock: true, allowWifiLock: true)`, `startService(serviceTypes: [ForegroundServiceTypes.dataSync], notificationTitle, notificationText)`; requests `POST_NOTIFICATIONS` via `FlutterForegroundTask.requestNotificationPermission()` on first start and continues if refused). On web every method is a no-op.

- [ ] **Step 1:** Add the package; manifest: `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_DATA_SYNC`, `POST_NOTIFICATIONS`, `WAKE_LOCK` permissions and the plugin's `<service android:name="com.pravera.flutter_foreground_task.service.ForegroundService" android:foregroundServiceType="dataSync" android:exported="false" />`.
- [ ] **Step 2:** Implement `ForegroundRunner`; in `session.dart` create `HostBackground(app, ForegroundRunner())` next to `HostSync` and dispose them together.
- [ ] **Step 3: Verify**: `flutter analyze lib test tool` → no issues; `flutter test --concurrency=2` → all pass; `flutter build apk --debug --target-platform android-arm64` → builds (debug, not handed out).
- [ ] **Step 4: Commit** `Android: keep hosting in the background during an event`.

### Task 5: Release and field check

- [ ] Bump to `1.12.0+5012` (pubspec + `lib/version.dart`), run `test/about_test.dart`.
- [ ] Web: clean release build, local smoke check, `firebase deploy --only hosting --project tcg-arena-app`, confirm `version.json` = 1.12.0.
- [ ] Android: `flutter build apk --release --split-per-abi`; the APK guard hook must pass; copy to `releases/duel-network-1.12.0-<abi>.apk`.
- [ ] CLAUDE.md: overlay (`withAgreedResults`, `by == 'agreed'`), background service and the Play Console foreground-service declaration needed before the Play release.
- [ ] Commit + push. Ask Gal to install arm64 on the S25+ and test: host locks the phone ≥10 min while two players agree → their screens and a third player's standings update; a new player joins while locked.
