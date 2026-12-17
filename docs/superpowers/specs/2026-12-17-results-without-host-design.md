# Results reach everyone without the host's phone awake

Date: 2026-12-17 · Status: proposed

## Why
Today an agreed result reaches the other players' Rounds / Standings only after the host's phone
(the only writer) wakes up and records it. A locked host phone = a room of players looking at stale data.
Gal: "I'd prefer it to update regardless of that."

## Approaches
- **A. Every phone works out agreed results itself (chosen, the fallback).** Members can already read all
  claims (`firestore.rules`, claims). Each player's phone overlays agreed results on its view of the round,
  so Rounds, Standings and My match update within seconds. The host's phone records them for good when it
  wakes, as today. Free, no rule change. Does not help joins.
- **B. Host's Android app keeps syncing in the background (chosen, the main path).** While the host runs a
  tournament that is underway, an Android foreground service with a persistent notification keeps the app's
  process (and HostSync) alive with the screen locked, so results and joins are recorded as they come in.
  Android host only; the web host still relies on A.
- **C. Server (Cloud Functions), rejected for now.** Needs the Blaze plan and a credit card. At this scale it
  would most likely cost $0 (2M invocations/month free; function images over 0.5 GB at $0.10/GB-month), but
  Gal's rule was: if it costs money, do A + B. Can be revisited.

## A: design
- Pure engine function in `lib/engine/online.dart`: `withAgreedResults(Tournament t, Iterable<Claim> claims)`
  returns a copy of `t` where each match of the current published round that has no result, isn't a bye and
  isn't host-cleared (`by == 'x'`), and resolves to `Confirmed`, gets that result with `by = 'agreed'`.
  The stored tournament is never changed by players.
- `PlayerSession` exposes the overlaid tournament to the player screens (Rounds, Standings, My match,
  final standings are untouched: finished events have every result recorded).
- A result shown from the overlay gets a small muted "awaiting host" mark in Rounds (pairing card) — the
  standings just count it.
- Once the host records it, the real result replaces the overlay (same value, mark disappears).
- If the host later changes it, the host's value wins (the overlay only fills empty results).

## B: design
- Package: `flutter_foreground_task` (well-used; Android foreground service from Flutter). Android only;
  on web and with no running event nothing changes.
- Runs while the signed-in host has a tournament that is started, not finished, and the app is open or in
  the background. Stops when the event finishes, is deleted, or the host signs out.
- Notification (ongoing, low priority, no sound): "Duel Network is running Friday Locals · results and
  joins update in the background". Tap opens the app.
- Asks for the notification permission (Android 13+) the first time a tournament starts; if refused, the
  service still runs (Android shows it in the task manager) — the event works as today.
- Service type `dataSync` (Android 14+ requires a type). Android 15 limits dataSync to 6 hours a day,
  longer than an event; past it the service stops and A still covers players.

## Constraints / risks (to verify on a real phone)
- Doze / battery savers (Samsung especially) may still throttle the network of a background app; must be
  tested on Gal's S25+ with the screen locked for 10+ minutes.
- Google Play: a foreground service type must be declared in Play Console (App content → Foreground
  service permissions), with a short explanation and possibly a video. Needed before the Play release.
- New APK required for B (version bump, split-per-abi, as always).

## Out of scope
Push notifications, joins while the web host is asleep, any server code.
