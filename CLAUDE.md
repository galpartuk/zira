# זירה (Zira) — tournament manager

Flutter Android app (+ web build for iPhone players; English by default, Hebrew/RTL optional; dark).
Online since 1.4.0 (branch `feature/online-tournaments`, spec/plan in `docs/superpowers/`): Firebase project
**`tcg-arena-app`** (Spark plan, Firestore `me-west1`, Auth Google + email). Memory gauge stays local (`zira.memory.v1`).

## Online architecture
- The **host's phone is the only writer** of `tournaments/{tid}` (whole `Tournament` JSON in `data`, minus a draft
  round, which sits in host-only `private/host`). Players write only `entries/{uid}` (join/drop) and
  `claims/{matchId}_{uid}` (result reports). `HostSync` (lib/state/host_sync.dart) applies them through the engine.
- Pure rules for this live in `lib/engine/online.dart` (`resolveClaims`, `applyEntries`, `matchUidsFor`...).
  Only `lib/cloud/`, `lib/state/host_sync.dart`, `player_session.dart`, `session.dart` import Firebase.
- `AppState` takes a `TournamentStore`: `PrefsStore` (tests, offline `ZiraApp()`), `CloudStore` once signed in
  (`CloudGate` in lib/state/session.dart attaches it and migrates old local tournaments once per uid).
- Removing an online player (before the start) **deletes** their entry, so the code lets them in again; blocking
  (entry `removed`) is a checkbox in the dialog. Needs the `entries` delete rule: deploy the rules before the app/web.
- Rounds made online are drafts (`Round.published == false`) until the host taps "Send to players".
- **Results without the host (1.12.0):** players' screens show results both players agreed on before the host's
  phone records them: `withAgreedResults` (lib/engine/online.dart) overlays them in `PlayerSession.view` with
  `Match.by == 'agreed'` ("Awaiting the host"); never stored. `Match.by` values: `c:/g:/p:<uid>` reported,
  `host`, `hr` (host result over reports), `dispute`, `x` (host cleared a reported result: reports never
  re-apply). Clearing `hr`/`dispute`/reported → `x`; clearing a plain `host` result → null.
- **Host background service (Android):** `HostBackground` (lib/state/host_background.dart) runs a foreground
  service (`ForegroundRunner`, flutter_foreground_task 11, type dataSync, manifest `stopWithTask=true`) while
  `runningEvent` exists: started, not finished, touched (created / round sent) in the last 12h. No TaskHandler:
  the service only keeps the process (and HostSync's listeners) alive. Never set
  `ForegroundTaskOptions.stopWithTask: true` (it stops the service on every screen lock). Android 15 caps dataSync
  at 6h/day. **Play release needs the foreground-service declaration** in Play Console (App content →
  Foreground service permissions: dataSync, with a short video of the hosting notification); the plugin also
  adds `RECEIVE_BOOT_COMPLETED` (inert, autoRunOnBoot off).
- Security rules: `firestore.rules`, tests `cd firebase && npm test` (needs JDK 21: portable one in
  `C:\Users\Owner\tools\jdk-21.0.13+9`, set JAVA_HOME/PATH for the command). Deploy:
  `firebase deploy --only firestore:rules --project tcg-arena-app`. Firebase CLI 15.36 is global (v13 is broken on Node 22).
- Google sign-in needs every signing SHA-1/256 registered (release + debug done). If published on Play, also add
  Play App Signing's SHA-1 (`firebase apps:android:sha:create`).
- Web build: if a release web build shows a blank page with a `channel-error`, delete `build/web` and
  `.dart_tool/flutter_build` and rebuild (stale plugin registrant).
- **Web is live** at https://duel-network.web.app (Firebase Hosting site `duel-network`, players without the APK;
  the default site tcg-arena-app.web.app is disabled — don't re-enable it). Deploy:
  `rm -rf build/web .dart_tool/flutter_build && flutter build web --release && firebase deploy --only hosting --project tcg-arena-app`.
- Display name is **Duel Network** (since 1.5.2: app name, Android label, web title). The package id stays
  `com.galpartuk.zira` — changing it would make a different app. Release APKs are named `duel-network-x.y.z-<abi>.apk`.
- Screens for design reviews: `flutter test tool/shots --update-goldens` → `tool/shots/out/*.png` (sample data;
  variants he/en/light/neon/neonlight/classic + `wide` = web on a 1440x900 computer). On a wide screen `AppFrame`
  (lib/theme.dart) shows the app as a centred 600px column. Polish screenshots: `.claude/polish/` (git-ignored).
- Rubik has no arrow glyphs (→ ←): they render as boxes on web. Use `›` (it mirrors in RTL) or words.
- On this low-RAM PC run analyze, tests and shots as separate commands (`flutter test --concurrency=2`);
  chained in one command they got killed for low memory.

## Layout
- `lib/engine/` — pure Dart, no Flutter imports. Models + JSON, standings/tiebreakers,
  Swiss/round-robin pairing, top cut, placements, prize split, memory gauge rules.
  **All rules logic lives here and is covered by `test/engine_test.dart`.**
- `lib/state/app_state.dart` — ChangeNotifier; every mutation calls `changed()` (notify + save).
- `lib/screens/` — tournaments list, create, tournament screen (tabs in `screens/tabs/`).
- `lib/tools/` — dice, coin, rock-paper-scissors, Digimon memory gauge.
- `tool/seed.dart` — demo tournaments JSON for screenshots; `tool/make_icons.py` — icons.

## Language
- `lib/l10n.dart`: `Lang` (ChangeNotifier, prefs key `zira.lang`, default `en`) + `S.t.xxx` strings,
  English and Hebrew side by side (same pattern as Judgemon). Hebrew flips the app to RTL.
  Toggle: the "עב"/"EN" button (`LangButton`) in the app bar of the tournaments and tools screens.
- The engine is language-free: it returns data (`topRoundSize`, `MatchResult`, preset percent lists);
  `S` formats it. Never put user-visible text in `lib/engine/`.
- `PrizeConfig.unit` is a code (`packs` / `ILS`); `unitFromJson` maps old saves ("₪", "חבילות", "בוסטרים").
- Widget tests that check overflow load the real Rubik font (`loadHeebo` in `test/l10n_test.dart`).
- Look (1.6.0, Gal picked direction "B / arena"): dark by default, light optional (`Looks` in `lib/theme.dart`,
  prefs key `zira.theme`, sun/moon `LookButton` on the tools tab + the tournaments menu). `Z.xxx` colours are
  **getters** that follow the look, so they can't be used in `const` expressions. Roles: `Z.accent` = primary action
  (white on dark, ink on light), `Z.blue` = me / live, `Z.coral` = opponent, `Z.amber` = waiting / unconfirmed.
  Fonts: Rubik (text, has Hebrew) and Barlow Condensed (`Z.digits`, big numbers only). No gold.
- The player's waiting card (`lib/widgets/lobby_card.dart`) animates forever: tests that show it set
  `lobbyAnimations = false`, or `pumpAndSettle` never returns.

## Rules implemented (researched from Bandai Digimon event rules)
- Points: win 3, draw 1, loss 0. Swiss time-out with no winner is reported as a **0-0 draw** (1 each);
  old saved double-loss results still load and count 0 each.
- Tiebreakers: points → OMW% → OOMW% → random (fixed `tieRand` per player). OMW floor 33% (configurable).
- Bye → lowest-ranked player without a bye, counts as a win, not an opponent.
- Swiss rounds by attendance table in `recommendedSwissRounds`. Top cut seeded 1v8, 4v5, 2v7, 3v6.
- Top-cut time-out procedure text shown in the result sheet (extra turns, then security/deck/...).
- Memory gauge: the turn changes **only** on End turn (Gal, 2026-11-17: the app can't know whether crossing
  really ended the turn). A cost that would pass the opponent's 10 can't be paid (`canPay`). No auto-pass and no "pass = 3" button: the player sets the marker and ends the turn.

## Build / release
- This PC has ~7.3 GB RAM: `android/gradle.properties` heap is set to 1536m — keep it.
- Release key: `C:\Users\Owner\keys\zira-release.jks` (credentials txt next to it), wired via
  `android/key.properties` (git-ignored).
- **Always** `flutter build apk --release --split-per-abi` (first release was split: arm64 = 2001).
  Bump `version:` in pubspec for every APK. Copies go in `releases/` (git-ignored).
- The About page shows `appVersion` from `lib/version.dart`: bump it together with pubspec (a test checks).
  README screenshots live in `docs/screenshots/` (made from `tool/shots/out`, fictional player names only).
  CI: `.github/workflows/ci.yml` runs analyze + tests on main.
- Visual check: `flutter build web`, serve `build/web`, screenshot with Playwright (system Chrome,
  `channel="chrome"`), seed localStorage key `flutter.zira.tournaments.v1`.

## Rules: links only (decided 2026-11-10)
- The full in-app rules + Q&A + smart search moved to a separate app, **Judgemon**
  (C:\Users\Owner\judgemon, repo galpartuk/judgemon). Zira keeps only the quick links screen
  (`lib/tools/rules_screen.dart`). The experiment lives on branch `feature/rules-in-app` (tags v1.1.0, v1.2.0 era).
- Versions jumped 1.0.3 → 1.2.1 on main because 1.1.0/1.2.0 (from the branch) were installed on
  Gal's phone; main must stay above them (last branch build: 1.2.0+6 → arm64 2006).

## Process
- Tests: `flutter test` (the Stop-hook test gate, from `.claude/project.json`). Firestore rules tests
  (`cd firebase && npm test`) are separate: they need the JDK 21 emulator, so they're not in the gate.
- Format: `dart format lib test tool` (line width 120, set in `analysis_options.yaml`); CI fails on unformatted
  code. Lints: `flutter_lints` 6, `flutter analyze lib test tool` must stay at 0 issues.
- CI (`.github/workflows/ci.yml`): job `test` = format check + analyze + `flutter test`; job `rules` = Firestore
  rules tests on the emulator (Node 22 + JDK 21).
- Line endings: `.gitattributes` stores text as LF; `.editorconfig` sets the editor defaults.
- After a plugin update, a Gradle error like `Unresolved reference` inside a plugin (seen with firebase_auth 7.2,
  which moved from Java to Kotlin) is a stale cache: `rm -rf build/<plugin>` and rebuild.
- auto_commit: yes (from `.claude/project.json`) — commit each finished, verified task, then push to GitHub (Gal, 2026-12-17: "you can always push to GitHub").
