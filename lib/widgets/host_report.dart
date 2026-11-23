import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../engine/models.dart';
import '../engine/online.dart';
import '../l10n.dart';
import '../state/app_state.dart';
import '../state/session.dart';
import 'common.dart';
import 'my_match_card.dart';
import 'result_sheet.dart';

/// The host puts in (or decides) the result of [m].
Future<void> hostReport(BuildContext context, Tournament t, Round round, Match m) async {
  final app = context.read<AppState>();
  final sync = hostSyncOf(context, listen: false);
  final st = sync?.stateOf(t, m);
  final disputed = st is Disputed && m.result == null;
  if (st is Disputed && disputed) {
    String who(Claim c) => t.players.firstWhere((p) => p.uid == c.uid).name;
    final pick = await showDialog<Object>(
      context: context,
      builder: (c) => SimpleDialog(
        title: Text(S.t.chooseResult),
        children: [
          for (final cl in [st.a, st.b])
            SimpleDialogOption(
              onPressed: () => Navigator.pop(c, cl.result),
              child: Text(S.t.claimedBy(who(cl), S.t.scoreText(cl.result, bestOf: t.bestOfFor(round.stage)))),
            ),
          SimpleDialogOption(onPressed: () => Navigator.pop(c, 'other'), child: Text(S.t.otherResult)),
        ],
      ),
    );
    if (!context.mounted || pick == null) return; // tapped outside: nothing decided
    if (pick is MatchResult) {
      app.setResult(t, m, pick, by: 'dispute');
      return;
    }
  }
  final own = sync != null && sync.isOwnMatch(t, m);
  // The host's own match shows the host first (blue), like their match card.
  final flip = own && t.player(m.p2)?.uid == sync.uid;
  final picked = await showModalBottomSheet<MatchResult>(
    context: context,
    isScrollControlled: true,
    builder: (_) => ResultSheet(
      p1: t.nameOf(flip ? m.p2 : m.p1),
      p2: t.nameOf(flip ? m.p1 : m.p2),
      bestOf: t.bestOfFor(round.stage),
      elimination: round.stage == Stage.top,
      current: flip ? m.result?.flipped : m.result,
    ),
  );
  if (picked == null || !context.mounted) return;
  if (identical(picked, ResultSheet.clear)) {
    app.setResult(t, m, null);
    return;
  }
  final r = flip ? picked.flipped : picked;
  if (own && m.result == null && !disputed) {
    // The host's own match: a player report the opponent has to confirm.
    await sync.reportOwn(t, m, r);
    if (context.mounted) toast(context, sentText(t, flip ? m.p1 : m.p2, isHost: true));
    return;
  }
  app.setResult(t, m, r);
}
