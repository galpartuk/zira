import 'package:flutter/material.dart';

import '../engine/models.dart';
import '../l10n.dart';
import '../theme.dart';
import 'common.dart';

/// Points for a win / draw and the tiebreakers, in order. Tiebreakers can be
/// switched off and moved up or down; a random draw always comes last.
class ScoringEditor extends StatelessWidget {
  final int winPoints;
  final int drawPoints;
  final List<String> tiebreakers;

  /// Null = locked (shown, not editable).
  final void Function(int win, int draw, List<String> tiebreakers)? onChanged;

  const ScoringEditor({
    super.key,
    required this.winPoints,
    required this.drawPoints,
    required this.tiebreakers,
    required this.onChanged,
  });

  bool get _isDefault => winPoints == 3 && drawPoints == 1 && tiebreakers.join(',') == defaultTiebreakers.join(',');

  @override
  Widget build(BuildContext context) {
    final on = onChanged;
    final off = allTiebreakers.where((x) => !tiebreakers.contains(x)).toList();
    void set({int? win, int? draw, List<String>? tb}) =>
        on?.call(win ?? winPoints, draw ?? drawPoints, tb ?? tiebreakers);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingRow(
          title: S.t.winPointsLabel,
          child: Stepper2(
            value: winPoints,
            min: 1,
            max: 10,
            onChanged: on == null ? null : (v) => set(win: v),
          ),
        ),
        const Divider(),
        SettingRow(
          title: S.t.drawPointsLabel,
          child: Stepper2(
            value: drawPoints,
            min: 0,
            max: winPoints,
            onChanged: on == null ? null : (v) => set(draw: v),
          ),
        ),
        const Divider(),
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(S.t.tiebreakersLabel, style: const TextStyle(fontWeight: FontWeight.w600)),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 2, bottom: 6),
          child: Text(S.t.tiebreakersHint, style: TextStyle(color: Z.muted, fontSize: 12.5)),
        ),
        for (var i = 0; i < tiebreakers.length; i++)
          _row(
            key: ValueKey('tb-${tiebreakers[i]}'),
            n: '${i + 1}',
            label: S.t.tbName(tiebreakers[i]),
            on: true,
            up: on == null || i == 0
                ? null
                : () => set(
                    tb: [...tiebreakers]
                      ..insert(i - 1, tiebreakers[i])
                      ..removeAt(i + 1),
                  ),
            down: on == null || i == tiebreakers.length - 1
                ? null
                : () => set(
                    tb: [...tiebreakers]
                      ..insert(i + 2, tiebreakers[i])
                      ..removeAt(i),
                  ),
            toggle: on == null ? null : () => set(tb: [...tiebreakers]..removeAt(i)),
          ),
        for (final x in off)
          _row(
            key: ValueKey('tb-$x'),
            n: '–',
            label: S.t.tbName(x),
            on: false,
            toggle: on == null ? null : () => set(tb: [...tiebreakers, x]),
          ),
        if (on != null && !_isDefault)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              icon: const Icon(Icons.restart_alt_rounded, size: 18),
              label: Text(S.t.bandaiDefault),
              onPressed: () => on(3, 1, [...defaultTiebreakers]),
            ),
          ),
      ],
    );
  }

  Widget _row({
    required Key key,
    required String n,
    required String label,
    required bool on,
    VoidCallback? up,
    VoidCallback? down,
    VoidCallback? toggle,
  }) {
    return Padding(
      key: key,
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          SizedBox(
            width: 22,
            child: Text(
              n,
              style: TextStyle(color: Z.muted, fontWeight: FontWeight.w700, fontFeatures: Z.tabular),
            ),
          ),
          Expanded(
            child: Text(label, style: TextStyle(fontSize: 13.5, color: on ? Z.text : Z.muted)),
          ),
          if (on) ...[
            IconButton(
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.arrow_upward_rounded, size: 18),
              onPressed: up,
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.arrow_downward_rounded, size: 18),
              onPressed: down,
            ),
          ],
          Checkbox(value: on, onChanged: toggle == null ? null : (_) => toggle()),
        ],
      ),
    );
  }
}
