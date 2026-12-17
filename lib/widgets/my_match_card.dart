import 'dart:async';

import 'package:flutter/material.dart';

import '../engine/models.dart';
import '../engine/online.dart';
import '../l10n.dart';
import '../theme.dart';
import 'result_sheet.dart';

/// Where the signed-in player stands in the current round: their match, its
/// opponent and table, and the result state. Null pieces mean "nothing to show".
class MyMatchInfo {
  final Player me;
  final Round round;
  final Match match;
  const MyMatchInfo(this.me, this.round, this.match);

  bool get iAmP1 => match.p1 == me.id;
  String? get opponentId => iAmP1 ? match.p2 : match.p1;

  static MyMatchInfo? of(Tournament t, String uid) {
    final me = t.players.where((p) => p.uid == uid).firstOrNull;
    final r = t.currentRound;
    if (me == null || me.dropped || r == null || !r.published) return null;
    final m = r.matches.where((m) => m.involves(me.id)).firstOrNull;
    return m == null ? null : MyMatchInfo(me, r, m);
  }
}

/// "You won 2-1" / "You lost 1-2" / "Draw 1-1", always from the viewer's side.
String myResultText(MatchResult r, bool iAmP1) {
  final mine = iAmP1 ? r.g1 : r.g2;
  final theirs = iAmP1 ? r.g2 : r.g1;
  final won = (r.outcome == Outcome.p1 && iAmP1) || (r.outcome == Outcome.p2 && !iAmP1);
  final lost = (r.outcome == Outcome.p2 && iAmP1) || (r.outcome == Outcome.p1 && !iAmP1);
  if (won) return S.t.youWon(mine, theirs);
  if (lost) return S.t.youLost(mine, theirs);
  return S.t.myDraw(mine, theirs);
}

/// Who put the result in, from [viewerUid]'s point of view (null viewer =
/// neutral, for the host's list). Null when unknown (local events).
String? provenanceText(Tournament t, Match m, {required String? viewerUid}) {
  final by = m.by;
  if (by == null || m.result == null) return null;
  if (by == 'host' || by == hostOverReport) return S.t.byHost;
  if (by == 'dispute') return S.t.byDispute;
  if (by == agreedBy) return S.t.awaitingHost;
  final uid = by.substring(2);
  final reporter = t.players.where((p) => p.uid == uid).firstOrNull;
  if (reporter == null) return null;
  final otherId = m.p1 == reporter.id ? m.p2 : m.p1;
  final other = t.player(otherId);
  final you = viewerUid != null;
  if (by.startsWith('p:')) {
    return (you && reporter.uid == viewerUid) ? S.t.byYouUnconfirmed : S.t.byUnconfirmed(reporter.name);
  }
  if (by.startsWith('g:')) {
    return (you && reporter.uid == viewerUid) ? S.t.byYouVsGuest : S.t.byPlayer(reporter.name);
  }
  if (you && reporter.uid == viewerUid) return S.t.byYouAcceptedBy(other?.name ?? '?');
  if (you && other?.uid == viewerUid) return S.t.byThemAcceptedByYou(reporter.name);
  return S.t.byAccepted(reporter.name, other?.name ?? '?');
}

/// What to tell whoever just reported against [opponentId]: a guest has no app,
/// so nobody will be asked to confirm and the result already counts.
String sentText(Tournament t, String? opponentId, {required bool isHost}) {
  if (t.player(opponentId)?.uid != null) return S.t.resultSent(t.nameOf(opponentId));
  return isHost ? S.t.resultFinal : S.t.resultRecordedGuest;
}

/// Opens the result sheet for [info]'s match and returns the chosen result.
/// [current] (match orientation) is preselected, e.g. my own pending report.
Future<MatchResult?> pickResult(BuildContext context, Tournament t, MyMatchInfo info, {MatchResult? current}) async {
  final cur = current ?? info.match.result;
  final r = await showModalBottomSheet<MatchResult>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => ResultSheet(
      // Always me first (blue), like the match card.
      p1: info.me.name,
      p2: t.nameOf(info.opponentId),
      bestOf: t.bestOfFor(info.round.stage),
      elimination: info.round.stage == Stage.top,
      current: info.iAmP1 ? cur : cur?.flipped,
    ),
  );
  if (r == null || identical(r, ResultSheet.clear)) return null;
  return info.iAmP1 ? r : r.flipped;
}

/// The signed-in player's current match. Used by players and by a host who
/// also plays.
class MyMatchCard extends StatefulWidget {
  final Tournament t;
  final String uid;
  final ClaimState state;
  final Future<void> Function(MatchResult) onReport;

  /// Set for the host who also plays: settles a dispute in their own match.
  final VoidCallback? onResolve;

  /// Takes less room, for the host's list of matches.
  final bool compact;

  const MyMatchCard({
    super.key,
    required this.t,
    required this.uid,
    required this.state,
    required this.onReport,
    this.onResolve,
    this.compact = false,
  });

  @override
  State<MyMatchCard> createState() => _MyMatchCardState();
}

/// How long to wait for the server before saying a report is saved offline.
Duration sendWait = const Duration(seconds: 8);

class _MyMatchCardState extends State<MyMatchCard> {
  /// A report is on its way: buttons wait, so a slow venue wifi can't double-send.
  bool _sending = false;

  Tournament get t => widget.t;

  /// Sends [r]. [confirming] = agreeing with the opponent's report.
  Future<void> _report(MyMatchInfo info, MatchResult r, {bool confirming = false}) async {
    if (_sending) return;
    setState(() => _sending = true);
    try {
      String? msg;
      // Offline, Firestore keeps the write and sends it later; its future only
      // completes then. Don't hold the buttons hostage meanwhile.
      await widget.onReport(r).timeout(sendWait, onTimeout: () => msg = S.t.savedOffline);
      if (!mounted) return;
      msg ??= confirming ? S.t.confirmedToast : sentText(t, info.opponentId, isHost: widget.onResolve != null);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(msg!)));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(S.t.notSent)));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid = widget.uid;
    final compact = widget.compact;
    final me = t.players.where((p) => p.uid == uid).firstOrNull;
    if (me == null) {
      return (t.finished || !t.acceptsNewPlayers)
          ? _Message(icon: Icons.block_rounded, text: S.t.joinClosedLate)
          : _Message(icon: Icons.hourglass_top_rounded, text: S.t.notInEventYet);
    }
    if (me.dropped) return _Message(icon: Icons.logout_rounded, text: S.t.youDropped);
    final info = MyMatchInfo.of(t, uid);
    if (info == null) return _Message(icon: Icons.schedule_rounded, text: S.t.waitingNextRound);

    final m = info.match;
    final opp = t.nameOf(info.opponentId);
    final busy = _sending;
    Future<void> pickAndReport([MatchResult? current]) async {
      final r = await pickResult(context, t, info, current: current);
      if (r != null && mounted) await _report(info, r);
    }

    // A small spinner in place of a label while a report is on its way.
    Widget label(String text) =>
        busy ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.2)) : Text(text);

    final state = widget.state;
    final (Object key, Widget status) = switch (state) {
      _ when m.isBye => ('bye', _Status(color: Z.win, icon: Icons.check_circle_rounded, title: S.t.byeAutoWin)),
      _ when m.result != null => (
        'final-${m.result!.outcome}-${m.result!.g1}-${m.result!.g2}',
        _Status(
          color: Z.win,
          icon: Icons.check_circle_rounded,
          title: myResultText(m.result!, info.iAmP1),
          subtitle: provenanceText(t, m, viewerUid: uid) ?? S.t.resultFinal,
        ),
      ),
      // Against a guest (no app) my report alone counts: I can still fix it.
      Confirmed(:final result) when t.player(info.opponentId)?.uid == null => (
        'guest-${result.outcome}-${result.g1}-${result.g2}',
        _Status(
          color: Z.win,
          icon: Icons.check_circle_rounded,
          title: S.t.youReportedScore(myResultText(result, info.iAmP1)),
          subtitle: S.t.resultRecordedGuest,
          buttons: [OutlinedButton(onPressed: busy ? null : () => pickAndReport(result), child: label(S.t.change))],
        ),
      ),
      Confirmed(:final result) => (
        'agreed',
        _Status(
          color: Z.win,
          icon: Icons.handshake_rounded,
          title: S.t.agreedResult(myResultText(result, info.iAmP1)),
          subtitle: S.t.agreedBody,
        ),
      ),
      Pending(by: final c) when c.uid == uid => (
        'mine-${c.result.outcome}-${c.result.g1}-${c.result.g2}',
        _Status(
          color: Z.amber,
          icon: Icons.hourglass_top_rounded,
          title: S.t.waitingFor(opp),
          subtitle: S.t.youReportedScore(myResultText(c.result, info.iAmP1)),
          buttons: [OutlinedButton(onPressed: busy ? null : () => pickAndReport(c.result), child: label(S.t.change))],
        ),
      ),
      Pending(by: final c) => (
        'theirs-${c.result.outcome}-${c.result.g1}-${c.result.g2}',
        _Status(
          color: Z.blue,
          icon: Icons.notifications_active_rounded,
          title: S.t.opponentReportedTitle(opp),
          subtitle: myResultText(c.result, info.iAmP1),
          buttons: [
            OutlinedButton(onPressed: busy ? null : pickAndReport, child: Text(S.t.disputeResult)),
            FilledButton(
              onPressed: busy ? null : () => _report(info, c.result, confirming: true),
              child: label(S.t.confirmResult),
            ),
          ],
        ),
      ),
      Disputed() => (
        'dispute',
        _Status(
          color: Z.danger,
          icon: Icons.gavel_rounded,
          title: S.t.disputeSent,
          subtitle: widget.onResolve == null ? S.t.disputeBody : S.t.disputeBodyHost,
          buttons: [
            if (widget.onResolve != null) FilledButton(onPressed: widget.onResolve, child: Text(S.t.resolveDispute)),
          ],
        ),
      ),
      _ => (
        'report',
        SizedBox(
          height: 52,
          child: FilledButton.icon(
            onPressed: busy ? null : pickAndReport,
            icon: busy ? const SizedBox.shrink() : const Icon(Icons.edit_note_rounded),
            label: busy
                ? label('')
                : Text(S.t.reportResult, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          ),
        ),
      ),
    };

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: compact ? const EdgeInsets.all(12) : const EdgeInsets.fromLTRB(18, 16, 18, 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (compact)
              Text(
                '${S.t.myMatch} · ${m.isBye ? 'BYE' : S.t.table(m.table)}',
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              )
            else
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  if (!m.isBye) ...[
                    // The seat is what a player looks for: a labelled number.
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          S.t.tableCaption,
                          style: TextStyle(
                            fontSize: 10.5,
                            letterSpacing: 1.2,
                            fontWeight: FontWeight.w700,
                            color: Z.muted,
                          ),
                        ),
                        Text(
                          '${m.table}',
                          style: TextStyle(
                            fontFamily: Z.digits,
                            fontSize: 44,
                            height: 1,
                            fontWeight: FontWeight.w700,
                            color: Z.text,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(width: 14),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(S.t.myMatch, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                        Text(
                          '${S.t.roundLabel(info.round)} · ${m.isBye ? 'BYE' : S.t.table(m.table)}',
                          style: TextStyle(fontSize: 13, color: Z.muted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            SizedBox(height: compact ? 8 : 14),
            if (!m.isBye) ...[
              DuelBanner(me: info.me.name, opponent: opp, dense: compact),
              SizedBox(height: compact ? 8 : 14),
            ],
            // Each state change (reported / confirmed / final) fades and resizes
            // instead of jumping.
            AnimatedSize(
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 260),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                transitionBuilder: (child, a) => FadeTransition(
                  opacity: a,
                  child: SlideTransition(
                    position: Tween(begin: const Offset(0, .04), end: Offset.zero).animate(a),
                    child: child,
                  ),
                ),
                layoutBuilder: (current, previous) =>
                    Stack(alignment: Alignment.topCenter, fit: StackFit.passthrough, children: [...previous, ?current]),
                child: KeyedSubtree(key: ValueKey(key), child: status),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A coloured status block: icon, title, optional subtitle and buttons.
class _Status extends StatelessWidget {
  final Color color;
  final IconData icon;
  final String title;
  final String? subtitle;
  final List<Widget> buttons;

  const _Status({required this.color, required this.icon, required this.title, this.subtitle, this.buttons = const []});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .12),
        border: Border.all(color: color.withValues(alpha: .55)),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 26),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700, color: color),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(subtitle!, style: TextStyle(fontSize: 14, color: Z.text)),
                    ],
                  ],
                ),
              ),
            ],
          ),
          if (buttons.isNotEmpty) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                for (var i = 0; i < buttons.length; i++) ...[
                  if (i > 0) const SizedBox(width: 10),
                  Expanded(child: SizedBox(height: 46, child: buttons[i])),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _Message extends StatelessWidget {
  final IconData icon;
  final String text;
  const _Message({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 22),
      child: Row(
        children: [
          Icon(icon, color: Z.muted),
          const SizedBox(width: 12),
          Expanded(
            child: Text(text, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    ),
  );
}

/// Pops up a dialog the moment the opponent reports a result for my match,
/// wherever I am in the tournament screen. Wrap the screen body with it.
class ClaimPrompt extends StatefulWidget {
  final Tournament? t;
  final String uid;
  final ClaimState state;
  final Future<void> Function(MatchResult) onReport;
  final Widget child;

  const ClaimPrompt({
    super.key,
    required this.t,
    required this.uid,
    required this.state,
    required this.onReport,
    required this.child,
  });

  @override
  State<ClaimPrompt> createState() => _ClaimPromptState();
}

class _ClaimPromptState extends State<ClaimPrompt> {
  /// Claims already shown, so each report pops up once.
  final _shown = <String>{};
  bool _open = false;
  String? _openMatchId;
  BuildContext? _dialogCtx;

  /// The pop-up still makes sense: same match, no result yet, the opponent's
  /// report still waiting for me.
  bool _stillOpenFor(String matchId) {
    final t = widget.t;
    final s = widget.state;
    if (t == null) return false;
    final info = MyMatchInfo.of(t, widget.uid);
    return info != null &&
        info.match.id == matchId &&
        info.match.result == null &&
        s is Pending &&
        s.by.matchId == matchId &&
        s.by.uid != widget.uid;
  }

  @override
  void didUpdateWidget(ClaimPrompt old) {
    super.didUpdateWidget(old);
    // The host moved on (or decided) while the pop-up was up: close it.
    final ctx = _dialogCtx;
    if (_open && _openMatchId != null && !_stillOpenFor(_openMatchId!) && ctx != null && ctx.mounted) {
      Navigator.of(ctx).pop('stale');
    }
    _maybePrompt();
  }

  @override
  void initState() {
    super.initState();
    _maybePrompt();
  }

  void _maybePrompt() {
    final t = widget.t;
    final s = widget.state;
    if (t == null || s is! Pending || s.by.uid == widget.uid || _open) return;
    final info = MyMatchInfo.of(t, widget.uid);
    if (info == null || info.match.result != null || s.by.matchId != info.match.id) return;
    final key = '${s.by.matchId}|${s.by.result.toJson()}';
    if (!_shown.add(key)) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => _show(t, info, s.by));
  }

  Future<void> _show(Tournament t, MyMatchInfo info, Claim c) async {
    if (!mounted) return;
    _open = true;
    _openMatchId = info.match.id;
    final opp = t.nameOf(info.opponentId);
    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) {
        _dialogCtx = ctx;
        return AlertDialog(
          icon: Icon(Icons.notifications_active_rounded, color: Z.blue, size: 34),
          title: Text(
            S.t.opponentReportedTitle(opp),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, height: 1.3),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('${S.t.roundLabel(info.round)} · ${S.t.table(info.match.table)}', style: TextStyle(color: Z.muted)),
              const SizedBox(height: 12),
              Text(
                myResultText(c.result, info.iAmP1),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Text(
                S.t.confirmQuestion,
                textAlign: TextAlign.center,
                style: TextStyle(color: Z.muted),
              ),
            ],
          ),
          // One clear primary action, full width; the others below it.
          actionsPadding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
          actions: [
            SizedBox(
              width: double.infinity,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FilledButton(
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                    onPressed: () => Navigator.pop(ctx, 'confirm'),
                    child: Text(S.t.confirmResult),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                    onPressed: () => Navigator.pop(ctx, 'dispute'),
                    child: Text(S.t.disputeResult),
                  ),
                  const SizedBox(height: 4),
                  TextButton(
                    style: TextButton.styleFrom(foregroundColor: Z.muted, minimumSize: const Size.fromHeight(44)),
                    onPressed: () => Navigator.pop(ctx, 'later'),
                    child: Text(S.t.later),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
    _open = false;
    _dialogCtx = null;
    final matchId = _openMatchId!;
    _openMatchId = null;
    if (!mounted || choice == 'stale') return;
    if (choice == 'confirm' && _stillOpenFor(matchId)) {
      await _send(c.result, S.t.confirmedToast);
    } else if (choice == 'dispute') {
      final r = await pickResult(context, t, info);
      // The round may have moved on while the sheet was open.
      if (r != null && mounted && _stillOpenFor(matchId)) await _send(r, S.t.resultSent(opp));
    }
  }

  /// Sends from the pop-up, and says what happened (or that it failed).
  Future<void> _send(MatchResult r, String okText) async {
    String msg = okText;
    try {
      await widget.onReport(r).timeout(sendWait, onTimeout: () => msg = S.t.savedOffline);
    } catch (_) {
      msg = S.t.notSent;
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// The two players of a match, side by side in their colours: me in blue,
/// the opponent in coral (the same sides as the memory gauge).
class DuelBanner extends StatelessWidget {
  final String me;
  final String opponent;
  final bool dense;
  const DuelBanner({super.key, required this.me, required this.opponent, this.dense = false});

  @override
  Widget build(BuildContext context) {
    Widget side(String label, String name, Color color, {required bool end}) => Expanded(
      child: Container(
        color: Color.alphaBlend(color.withValues(alpha: .2), Z.surface),
        padding: dense
            ? const EdgeInsets.symmetric(horizontal: 12, vertical: 7)
            : const EdgeInsets.fromLTRB(14, 14, 14, 16),
        child: Column(
          crossAxisAlignment: end ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            if (!dense) ...[
              Text(
                label,
                style: TextStyle(fontSize: 12, color: color, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 2),
            ],
            Text(
              name,
              maxLines: dense ? 1 : 2,
              overflow: TextOverflow.ellipsis,
              textAlign: end ? TextAlign.end : TextAlign.start,
              style: TextStyle(fontSize: dense ? 15 : 18, fontWeight: FontWeight.w600, height: 1.2),
            ),
          ],
        ),
      ),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Stack(
        alignment: Alignment.center,
        children: [
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [side(S.t.you, me, Z.blue, end: false), side(S.t.opponent, opponent, Z.coral, end: true)],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            decoration: BoxDecoration(color: Z.surface, borderRadius: BorderRadius.circular(99)),
            child: Text(
              S.t.vs,
              style: TextStyle(fontSize: 11.5, color: Z.muted, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
