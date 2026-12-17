import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../engine/models.dart';
import '../engine/online.dart';
import '../engine/pairing.dart';
import '../engine/prizes.dart';
import '../l10n.dart';
import '../state/player_session.dart';
import '../state/session.dart';
import '../theme.dart';
import '../tools/memory_screen.dart';
import '../widgets/common.dart';
import '../widgets/lobby_card.dart';
import '../widgets/my_match_card.dart';
import '../widgets/round_timer.dart';
import '../widgets/sprite_motion.dart';
import '../widgets/time_notice.dart';
import 'history_screen.dart';
import 'tabs/bracket_tab.dart';
import 'tabs/standings_tab.dart';

/// A tournament someone else hosts, as the signed-in player sees it (live).
class PlayerTournamentScreen extends StatelessWidget {
  final String tid;
  const PlayerTournamentScreen({super.key, required this.tid});

  @override
  Widget build(BuildContext context) {
    final db = dbOf(context)!;
    final uid = authOf(context, listen: false)!.user!.uid;
    return ChangeNotifierProvider(create: (_) => PlayerSession(db, tid, uid), child: const _PlayerView());
  }
}

class _PlayerView extends StatelessWidget {
  const _PlayerView();

  @override
  Widget build(BuildContext context) {
    final s = context.watch<PlayerSession>();
    // Shown with results the players agreed on, before the host records them.
    final t = s.view;
    if (s.gone) {
      return Scaffold(
        appBar: AppBar(),
        body: EmptyState(icon: Icons.event_busy, title: S.t.tournamentGone, body: ''),
      );
    }
    if (s.failed || (t == null && s.offline)) {
      return Scaffold(
        appBar: AppBar(),
        body: EmptyState(
          icon: Icons.wifi_off_rounded,
          title: S.t.loadFailed,
          body: S.t.loadFailedBody,
          action: FilledButton.icon(
            onPressed: s.retry,
            icon: const Icon(Icons.refresh_rounded),
            label: Text(S.t.tryAgain),
          ),
        ),
      );
    }
    // A back button even while loading: a bad network must never trap the player.
    if (t == null) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SpriteMotion(move: SpriteMove.roll, size: 56),
              const SizedBox(height: 16),
              Text(
                S.t.openingTournament,
                style: TextStyle(color: Z.muted, fontSize: 15, fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      );
    }
    final r = t.currentRound;
    final canDrop = s.me != null && !s.me!.dropped && !t.finished;
    final tabs = <(String, Widget)>[
      if (t.finished && t.resultsPublished) (S.t.finalResults, _Results(t: t, myId: s.me?.id)),
      (S.t.myMatch, _MyMatchTab(s: s, t: t)),
      (S.t.tabRounds, _Pairings(t: t, myId: s.me?.id)),
      if (t.format != TFormat.elimination)
        (
          S.t.tabStandings,
          t.started
              ? StandingsTab(t: t, myId: s.me?.id)
              : EmptyState(icon: Icons.leaderboard_outlined, title: S.t.standingsAfterRound1, body: ''),
        ),
      if (t.topCut > 0 || t.format == TFormat.elimination) (S.t.tabBracket, BracketTab(t: t, readOnly: true)),
    ];
    return DefaultTabController(
      length: tabs.length,
      initialIndex: 0, // finished + sent: the results tab is first
      child: Scaffold(
        appBar: AppBar(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(t.name, maxLines: 1, overflow: TextOverflow.ellipsis),
              if (r != null && !t.finished) Text(S.t.roundLabel(r), style: TextStyle(fontSize: 12.5, color: Z.muted)),
            ],
          ),
          actions: [
            if (!t.finished)
              IconButton(
                key: const ValueKey('open-memory'),
                tooltip: S.t.memoryGauge,
                icon: const Icon(Icons.linear_scale_rounded),
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const MemoryScreen())),
              ),
            if (t.finished && s.me != null)
              TextButton.icon(
                icon: const Icon(Icons.history_rounded, size: 20),
                label: Text(S.t.myRecord),
                onPressed: () =>
                    Navigator.push(context, MaterialPageRoute(builder: (_) => TournamentHistoryScreen(tid: s.tid))),
              ),
            if (canDrop)
              PopupMenuButton<String>(
                onSelected: (_) async {
                  final ok = await confirm(
                    context,
                    S.t.dropFromEvent,
                    S.t.dropFromEventBody,
                    ok: S.t.drop,
                    danger: true,
                  );
                  if (!ok) return;
                  try {
                    await s.drop();
                  } catch (_) {
                    if (context.mounted) toast(context, S.t.authError('network-request-failed'));
                  }
                },
                itemBuilder: (_) => [PopupMenuItem(value: 'drop', child: Text(S.t.dropFromEvent))],
              ),
          ],
          bottom: PreferredSize(
            preferredSize: Size.fromHeight(t.finished ? 82 : 46),
            child: Column(
              children: [
                if (t.finished)
                  Container(
                    width: double.infinity,
                    color: Z.win.withValues(alpha: .15),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                    child: Text(
                      t.resultsPublished ? S.t.tournamentOverFinal : S.t.waitingFinalResults,
                      style: TextStyle(color: Z.win, fontWeight: FontWeight.w700),
                    ),
                  ),
                TabBar(isScrollable: true, tabs: [for (final x in tabs) Tab(text: x.$1)]),
              ],
            ),
          ),
        ),
        body: ClaimPrompt(
          t: t,
          uid: s.uid,
          state: s.myState,
          onReport: s.report,
          child: Column(
            children: [
              _OfflineStrip(offline: s.offline),
              AnimatedSize(
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutCubic,
                child: SizedBox(
                  width: double.infinity,
                  child: TimeNotice(t: t, uid: s.uid, state: s.myState),
                ),
              ),
              Expanded(child: TabBarView(children: [for (final x in tabs) x.$2])),
            ],
          ),
        ),
      ),
    );
  }
}

class _MyMatchTab extends StatelessWidget {
  final PlayerSession s;
  final Tournament t;
  const _MyMatchTab({required this.s, required this.t});

  @override
  Widget build(BuildContext context) {
    final r = t.currentRound;
    final me = s.me;
    // Nothing to do yet: show that the screen is alive and who is in so far.
    LobbyCard? lobby;
    if (me == null && s.myStatus == EntryStatus.requested) {
      lobby = LobbyCard(
        t: t,
        uid: s.uid,
        color: Z.accent,
        title: S.t.requestSentTitle,
        subtitle: S.t.requestSentBody,
        offline: s.offline,
      );
    } else if (me == null && !t.finished && t.acceptsNewPlayers && s.myStatus == EntryStatus.joined) {
      lobby = LobbyCard(
        t: t,
        uid: s.uid,
        color: Z.blue,
        title: S.t.joiningTitle,
        subtitle: S.t.notInEventYet,
        offline: s.offline,
      );
    } else if (me != null && !me.dropped && !t.finished && MyMatchInfo.of(t, s.uid) == null) {
      lobby = LobbyCard(
        t: t,
        uid: s.uid,
        color: Z.win,
        title: S.t.youAreIn,
        subtitle: t.underway ? S.t.waitingNextRound : S.t.waitingHostStart,
        showPlayers: !t.underway,
        offline: s.offline,
      );
    }
    final called = me?.call != null && !me!.dropped && !t.finished;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // The call banner slides in rather than shoving the page down.
        AnimatedSize(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: called
              ? Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _CallBanner(call: me.call!),
                )
              : const SizedBox(width: double.infinity),
        ),
        if (r != null && !t.finished) ...[RoundTimer(t: t, readOnly: true), const SizedBox(height: 12)],
        // Lobby -> match (a round was sent) cross-fades instead of popping.
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 350),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          transitionBuilder: (child, a) => FadeTransition(
            opacity: a,
            child: ScaleTransition(scale: Tween(begin: .97, end: 1.0).animate(a), child: child),
          ),
          layoutBuilder: (current, previous) =>
              Stack(alignment: Alignment.topCenter, fit: StackFit.passthrough, children: [...previous, ?current]),
          child: KeyedSubtree(
            key: ValueKey(lobby == null ? 'match-${r?.number}' : 'lobby-${lobby.title}'),
            child: lobby ?? MyMatchCard(t: t, uid: s.uid, state: s.myState, onReport: s.report),
          ),
        ),
      ],
    );
  }
}

class _Pairings extends StatelessWidget {
  final Tournament t;
  final String? myId;
  const _Pairings({required this.t, required this.myId});

  @override
  Widget build(BuildContext context) {
    final r = t.currentRound;
    if (r == null) return EmptyState(icon: Icons.shuffle_rounded, title: S.t.waitingNextRound, body: '');
    final matches = [...r.matches]
      ..sort((a, b) => a.isBye == b.isBye ? a.table.compareTo(b.table) : (a.isBye ? 1 : -1));
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [for (final m in matches) _PairingCard(t: t, m: m, bestOf: t.bestOfFor(r.stage), myId: myId)],
    );
  }
}

/// One table: number, both names stacked (the winner bold, me in blue), score.
class _PairingCard extends StatelessWidget {
  final Tournament t;
  final Match m;
  final int bestOf;
  final String? myId;
  const _PairingCard({required this.t, required this.m, required this.bestOf, required this.myId});

  @override
  Widget build(BuildContext context) {
    final mine = myId != null && m.involves(myId!);
    final res = m.result;
    Widget name(String? id, bool won) => Text(
      t.nameOf(id),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: 15.5,
        fontWeight: won ? FontWeight.w700 : FontWeight.w500,
        color: id == myId ? Z.blue : (res != null && !won ? Z.muted : Z.text),
      ),
    );
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      color: mine ? Color.alphaBlend(Z.blue.withValues(alpha: .14), Z.surface) : null,
      shape: mine
          ? RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: Z.blue.withValues(alpha: .6)),
            )
          : null,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 16, 12),
        child: Row(
          children: [
            SizedBox(
              width: 44,
              child: Text(
                m.isBye ? 'BYE' : '${m.table}',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: Z.digits,
                  fontWeight: FontWeight.w700,
                  fontSize: m.isBye ? 17 : 26,
                  height: 1,
                  color: mine ? Z.blue : Z.muted,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: m.isBye
                  ? name(m.p1, false)
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        name(m.p1, res?.outcome == Outcome.p1),
                        const SizedBox(height: 4),
                        name(m.p2, res?.outcome == Outcome.p2),
                      ],
                    ),
            ),
            if (res != null) ...[
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    S.t.scoreText(res, bestOf: bestOf),
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: Z.muted,
                      fontFeatures: Z.tabular,
                    ),
                  ),
                  if (m.by == agreedBy) Text(S.t.awaitingHost, style: TextStyle(fontSize: 11.5, color: Z.amber)),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Final placements and prizes, once the host sent them: my result on top,
/// then the list with the top three marked.
class _Results extends StatelessWidget {
  final Tournament t;
  final String? myId;
  const _Results({required this.t, required this.myId});

  @override
  Widget build(BuildContext context) {
    final placements = finalPlacements(t);
    final prizes = tournamentPrizes(t);
    final prizeOf = {
      for (final l in prizes.lines)
        if (l.playerId != null && l.amount > 0) l.playerId!: S.t.amount(t.prizes.unit, l.amount),
    };
    final mine = placements.where((p) => p.playerId == myId).firstOrNull;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        if (mine != null) ...[
          _MyFinish(place: mine, of: placements.length, prize: prizeOf[mine.playerId]),
          const SizedBox(height: 16),
        ],
        for (final p in placements)
          Card(
            margin: const EdgeInsets.only(bottom: 8),
            color: p.playerId == myId ? Color.alphaBlend(Z.blue.withValues(alpha: .16), Z.surface) : null,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 16, 10),
              child: Row(
                children: [
                  _PlaceChip(place: p),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      t.nameOf(p.playerId),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w600,
                        color: p.playerId == myId ? Z.blue : Z.text,
                      ),
                    ),
                  ),
                  if (prizeOf[p.playerId] != null)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: Z.win.withValues(alpha: .14),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        prizeOf[p.playerId]!,
                        style: TextStyle(color: Z.win, fontWeight: FontWeight.w700, fontSize: 13.5),
                      ),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// The place number; the top three get a ringed chip.
class _PlaceChip extends StatelessWidget {
  final Placement place;
  const _PlaceChip({required this.place});

  @override
  Widget build(BuildContext context) {
    final top = place.groupFrom <= 3;
    return Container(
      width: 44,
      height: 44,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: top ? Z.raised : null,
        border: top ? Border.all(color: place.groupFrom == 1 ? Z.accent : Z.line, width: 2) : null,
      ),
      child: Text(
        place.label,
        textDirection: TextDirection.ltr,
        style: TextStyle(
          fontFamily: Z.digits,
          fontSize: place.label.length > 2 ? 16 : 22,
          fontWeight: FontWeight.w700,
          color: top ? Z.text : Z.muted,
        ),
      ),
    );
  }
}

/// "You finished 3rd of 6 · 1 pack", growing in once.
class _MyFinish extends StatelessWidget {
  final Placement place;
  final int of;
  final String? prize;
  const _MyFinish({required this.place, required this.of, required this.prize});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 600),
      curve: Curves.easeOutBack,
      builder: (_, v, child) => Opacity(
        opacity: v.clamp(0, 1),
        child: Transform.scale(scale: .92 + .08 * v, child: child),
      ),
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
        decoration: BoxDecoration(
          color: Color.alphaBlend(Z.blue.withValues(alpha: .14), Z.surface),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Z.blue.withValues(alpha: .55)),
        ),
        child: Row(
          children: [
            Text(
              place.label,
              textDirection: TextDirection.ltr,
              style: TextStyle(
                fontFamily: Z.digits,
                fontSize: 56,
                height: 1,
                fontWeight: FontWeight.w700,
                color: Z.blue,
              ),
            ),
            const SizedBox(width: 18),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    S.t.youFinished(place.groupFrom, place.groupTo, of),
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                  ),
                  if (prize != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      prize!,
                      style: TextStyle(color: Z.win, fontWeight: FontWeight.w700, fontSize: 15),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A thin amber strip while the phone has no connection to the server.
class _OfflineStrip extends StatelessWidget {
  final bool offline;
  const _OfflineStrip({required this.offline});

  @override
  Widget build(BuildContext context) {
    return AnimatedSize(
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      child: !offline
          ? const SizedBox(width: double.infinity)
          : Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
              color: Z.amber.withValues(alpha: .16),
              child: Row(
                children: [
                  Icon(Icons.wifi_off_rounded, size: 18, color: Z.amber),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(S.t.offlineBanner, style: TextStyle(fontSize: 13, color: Z.text)),
                  ),
                ],
              ),
            ),
    );
  }
}

/// The host called this player (deck check / see the judge after the match).
class _CallBanner extends StatelessWidget {
  final String call;
  const _CallBanner({required this.call});

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('call-banner'),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: Z.amber.withValues(alpha: .14),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Z.amber, width: 1.5),
      ),
      child: Row(
        children: [
          Icon(call == 'deck' ? Icons.style_outlined : Icons.gavel_rounded, color: Z.amber, size: 30),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  S.t.calledTitle,
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: Z.amber),
                ),
                const SizedBox(height: 2),
                Text(S.t.calledBody(call)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
