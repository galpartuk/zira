import 'package:flutter/material.dart';

import '../../engine/models.dart';
import '../../engine/pairing.dart';
import '../../engine/standings.dart';
import '../../l10n.dart';
import '../../theme.dart';
import '../../widgets/common.dart';

class StandingsTab extends StatelessWidget {
  final Tournament t;

  /// The viewing player's id: their row is marked (player view).
  final String? myId;
  const StandingsTab({super.key, required this.t, this.myId});

  @override
  Widget build(BuildContext context) {
    if (t.players.isEmpty) {
      return EmptyState(icon: Icons.leaderboard_outlined, title: S.t.noStandings, body: S.t.noStandingsBody);
    }
    final list = computeStandings(t);
    final cut = t.topRoundsList.isEmpty ? effectiveTopCut(t) : 0;
    final qualifiers = cut > 0 ? topCutQualifiers(t).toSet() : <String>{};
    final rounds = t.swissRoundsList.length;

    final head = TextStyle(fontSize: 12, color: Z.muted, fontWeight: FontWeight.w600);
    const num = TextStyle(fontSize: 14, fontFeatures: Z.tabular, fontWeight: FontWeight.w600);

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                rounds == 0 ? S.t.beforeRound1 : S.t.afterRounds(rounds, t.swissDone),
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
            ),
            IconButton(
              tooltip: S.t.copyStandings,
              icon: const Icon(Icons.copy_rounded),
              onPressed: () => copyText(context, _text(list), S.t.standingsWhat),
            ),
          ],
        ),
        if (cut > 0 && rounds > 0)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(S.t.cutMarked(cut), style: TextStyle(fontSize: 12.5, color: Z.muted)),
          ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            children: [
              SizedBox(width: 30, child: Text('#', style: head)),
              Expanded(child: Text(S.t.colPlayer, style: head)),
              SizedBox(
                width: 34,
                child: Text(S.t.colPts, style: head, textAlign: TextAlign.center),
              ),
              SizedBox(
                width: 46,
                child: Text(S.t.colRecord, style: head, textAlign: TextAlign.center),
              ),
              SizedBox(
                width: 42,
                child: Text(S.t.colWin, style: head, textAlign: TextAlign.center),
              ),
              SizedBox(
                width: 50,
                child: Text('OMW', style: head, textAlign: TextAlign.center),
              ),
              SizedBox(
                width: 50,
                child: Text('OOMW', style: head, textAlign: TextAlign.center),
              ),
            ],
          ),
        ),
        for (final s in list)
          Container(
            margin: const EdgeInsets.only(bottom: 4),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
            decoration: BoxDecoration(
              color: s.player.id == myId ? Color.alphaBlend(Z.blue.withValues(alpha: .18), Z.surface) : Z.surface,
              borderRadius: BorderRadius.circular(10),
              border: qualifiers.contains(s.player.id)
                  ? BorderDirectional(start: BorderSide(color: Z.accent, width: 3))
                  : null,
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 30,
                  child: Text(
                    '${s.rank}',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontFeatures: Z.tabular,
                      color: s.rank <= 3 ? Z.accent : Z.muted,
                    ),
                  ),
                ),
                Expanded(
                  child: Row(
                    children: [
                      Flexible(
                        child: Text(
                          s.player.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontWeight: FontWeight.w600, color: s.player.dropped ? Z.muted : Z.text),
                        ),
                      ),
                      if (s.player.dropped) ...[const SizedBox(width: 6), Pill(S.t.dropped, color: Z.danger)],
                    ],
                  ),
                ),
                SizedBox(
                  width: 34,
                  child: Text(
                    '${s.points}',
                    textAlign: TextAlign.center,
                    style: num.copyWith(fontWeight: FontWeight.w700, fontSize: 15.5),
                  ),
                ),
                SizedBox(
                  width: 46,
                  child: Text(s.record, textAlign: TextAlign.center, style: num),
                ),
                SizedBox(
                  width: 42,
                  child: Text(
                    s.gamesPlayed == 0 ? '–' : '${(s.gameRate * 100).round()}%',
                    key: ValueKey('win-${s.player.id}'),
                    textAlign: TextAlign.center,
                    style: num.copyWith(fontSize: 13),
                  ),
                ),
                SizedBox(
                  width: 50,
                  child: Text(
                    s.opponents.isEmpty ? '–' : _pct(s.omw),
                    textAlign: TextAlign.center,
                    style: num.copyWith(fontSize: 12.5, color: Z.muted),
                  ),
                ),
                SizedBox(
                  width: 50,
                  child: Text(
                    s.opponents.isEmpty ? '–' : _pct(s.oomw),
                    textAlign: TextAlign.center,
                    style: num.copyWith(fontSize: 12.5, color: Z.muted),
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 12),
        Text('${S.t.winLegend} ${S.t.standingsLegend}', style: TextStyle(color: Z.muted, fontSize: 12.5, height: 1.5)),
      ],
    );
  }

  /// One decimal, except 100% (which would not fit the column as "100.0%").
  static String _pct(double v) => v >= .9995 ? '100%' : pct(v);

  String _text(List<Standing> list) {
    final b = StringBuffer('${S.t.standingsHeader(t.name)}\n');
    for (final s in list) {
      b.writeln(
        '${s.rank}. ${s.player.name} — ${S.t.pts(s.points)} (${s.record})${s.player.dropped ? ' ${S.t.droppedTag}' : ''}',
      );
    }
    return b.toString();
  }
}
