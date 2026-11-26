import 'package:flutter/material.dart';

import '../engine/models.dart';
import '../engine/pairing.dart';
import '../l10n.dart';
import '../theme.dart';

/// Asks how late entries' missed rounds count (nothing / losses / wins), and
/// offers to pair one of them against the current round's bye. Nothing is
/// changed when the dialog is dismissed: the default stays "nothing".
/// Returns true when something changed.
Future<bool> lateEntryDialog(BuildContext context, Tournament t, List<Player> late) async {
  if (late.isEmpty) return false;
  final missed = late.map((p) => p.missed).reduce((a, b) => a > b ? a : b);
  final bye = openBye(t);
  final byeName = bye == null ? null : t.nameOf(bye.p1);
  var as = late.first.missedAs;
  var vsBye = false;
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, set) => AlertDialog(
        title: Text(S.t.lateTitle(late.map((p) => p.name).join(', '))),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (missed > 0) ...[
                Text(S.t.lateMissed(missed), style: TextStyle(color: Z.muted)),
                const SizedBox(height: 8),
                RadioGroup<LateAs>(
                  groupValue: as,
                  onChanged: (v) => set(() => as = v!),
                  child: Column(
                    children: [
                      for (final (v, label) in [
                        (LateAs.none, S.t.lateAsNone),
                        (LateAs.loss, S.t.lateAsLoss),
                        (LateAs.win, S.t.lateAsWin),
                      ])
                        RadioListTile<LateAs>(
                          value: v,
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          title: Text(label),
                        ),
                    ],
                  ),
                ),
              ],
              if (byeName != null && late.length == 1) ...[
                const Divider(),
                CheckboxListTile(
                  value: vsBye,
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: Text(S.t.lateVsBye(byeName)),
                  subtitle: Text(S.t.lateVsByeBody),
                  onChanged: (v) => set(() => vsBye = v!),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(S.t.cancel)),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(S.t.ok)),
        ],
      ),
    ),
  );
  if (ok != true) return false;
  for (final p in late) {
    p.missedAs = as;
  }
  if (vsBye) pairAgainstBye(t, late.single);
  return true;
}

/// Host: call a player to the judge (deck check / after the match), or cancel.
Future<bool> callPlayerDialog(BuildContext context, Player p) async {
  final v = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text(p.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          ),
          ListTile(
            leading: const Icon(Icons.style_outlined),
            title: Text(S.t.callDeck),
            selected: p.call == 'deck',
            onTap: () => Navigator.pop(context, 'deck'),
          ),
          ListTile(
            leading: const Icon(Icons.gavel_rounded),
            title: Text(S.t.callJudge),
            selected: p.call == 'judge',
            onTap: () => Navigator.pop(context, 'judge'),
          ),
          if (p.call != null)
            ListTile(
              leading: const Icon(Icons.close_rounded),
              title: Text(S.t.callClear),
              onTap: () => Navigator.pop(context, ''),
            ),
        ],
      ),
    ),
  );
  if (v == null) return false;
  p.call = v.isEmpty ? null : v;
  return true;
}
