import 'package:flutter/material.dart';

import '../engine/models.dart';
import '../l10n.dart';
import '../state/session.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/scoring_editor.dart';

/// New tournament: name, format, players and the main settings, who may join
/// (online) and, folded away, scoring and tiebreakers. Rounds and top cut
/// follow the recommended values for the player count until the organiser
/// changes them by hand.
class CreateTournamentScreen extends StatefulWidget {
  const CreateTournamentScreen({super.key});

  @override
  State<CreateTournamentScreen> createState() => _CreateTournamentScreenState();
}

class _CreateTournamentScreenState extends State<CreateTournamentScreen> {
  late final TextEditingController _name;
  final _players = TextEditingController();
  TFormat _format = TFormat.swiss;
  int _rounds = 3;
  bool _roundsTouched = false;
  int _top = 0; // default: no top cut
  int _swissBo = 3;
  int _topBo = 3;
  bool _third = false;
  int _minutes = 45;
  int _overtime = 5;
  String _joinMode = 'open';
  bool _shareQr = true;
  int _winPts = 3;
  int _drawPts = 1;
  List<String> _tb = [...defaultTiebreakers];
  int _floor = 33;

  @override
  void initState() {
    super.initState();
    final d = DateTime.now();
    _name = TextEditingController(text: S.t.defaultTournamentName(d.day, d.month));
    _players.addListener(_sync);
    _name.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _name.dispose();
    _players.dispose();
    super.dispose();
  }

  List<String> get _names =>
      _players.text.split(RegExp(r'[\n,]')).map((s) => s.trim()).where((s) => s.isNotEmpty).toList();

  void _sync() {
    final n = _names.length;
    setState(() {
      if (!_roundsTouched) _rounds = recommendedSwissRounds(n);
    });
  }

  @override
  Widget build(BuildContext context) {
    final n = _names.length;
    final rr = _format == TFormat.roundRobin;
    final elim = _format == TFormat.elimination;
    final online = authOf(context)?.user != null;
    const numStyle = TextStyle(fontSize: 17, fontWeight: FontWeight.w700, fontFeatures: Z.tabular);
    return Scaffold(
      appBar: AppBar(title: Text(S.t.newTournament)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 120),
        children: [
          TextField(
            controller: _name,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
            decoration: InputDecoration(labelText: S.t.tournamentName),
          ),
          SectionTitle(S.t.format),
          for (final (f, icon, explain) in [
            (TFormat.swiss, Icons.swap_horiz_rounded, S.t.swissExplain),
            (TFormat.roundRobin, Icons.autorenew_rounded, S.t.rrExplain),
            (TFormat.elimination, Icons.account_tree_outlined, S.t.elimExplain),
          ])
            _FormatCard(
              key: ValueKey('format-${f.name}'),
              icon: icon,
              title: S.t.formatName(f.index),
              body: explain,
              selected: _format == f,
              onTap: () => setState(() => _format = f),
            ),
          SectionTitle(S.t.playersTitle, trailing: Pill('$n', color: n >= 2 ? Z.accent : Z.muted)),
          TextField(
            controller: _players,
            minLines: 5,
            maxLines: 12,
            decoration: InputDecoration(hintText: S.t.playersHint),
          ),
          SectionTitle(S.t.settings),
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: Column(
                children: [
                  if (elim)
                    SettingRow(
                      title: S.t.rounds,
                      subtitle: S.t.setByPlayers,
                      child: Text('${_elimRounds(n)}', style: numStyle),
                    )
                  else if (!rr)
                    SettingRow(
                      title: S.t.swissRounds,
                      subtitle: S.t.recommendedFor(n, recommendedSwissRounds(n)),
                      child: Stepper2(
                        value: _rounds,
                        min: 1,
                        max: 15,
                        onChanged: (v) => setState(() {
                          _rounds = v;
                          _roundsTouched = true;
                        }),
                      ),
                    )
                  else
                    SettingRow(
                      title: S.t.rounds,
                      subtitle: S.t.setByPlayers,
                      child: Text('${rrRoundCount(n)}', style: numStyle),
                    ),
                  if (!elim) ...[
                    const Divider(),
                    SettingRow(
                      title: S.t.topCut,
                      subtitle: recommendedTopCut(n) > 0 ? S.t.topCutUsual(n, recommendedTopCut(n)) : S.t.topCutExplain,
                      child: DropdownButton<int>(
                        value: _top,
                        underline: const SizedBox(),
                        borderRadius: BorderRadius.circular(12),
                        items: [
                          0,
                          2,
                          4,
                          8,
                          16,
                          32,
                        ].map((v) => DropdownMenuItem(value: v, child: Text(v == 0 ? S.t.none : S.t.top(v)))).toList(),
                        onChanged: (v) => setState(() => _top = v!),
                      ),
                    ),
                    const Divider(),
                    SettingRow(
                      title: S.t.gamesPerRound,
                      child: _boPicker(_swissBo, (v) => setState(() => _swissBo = v)),
                    ),
                  ],
                  if (_top > 0 || elim) ...[
                    const Divider(),
                    SettingRow(title: S.t.gamesPerTop, child: _boPicker(_topBo, (v) => setState(() => _topBo = v))),
                    const Divider(),
                    SettingRow(
                      title: S.t.thirdPlaceMatch,
                      child: Switch(value: _third, onChanged: (v) => setState(() => _third = v)),
                    ),
                  ],
                  const Divider(),
                  SettingRow(
                    title: S.t.roundTime,
                    child: Stepper2(
                      value: _minutes,
                      min: 5,
                      max: 120,
                      format: (v) => '$v′',
                      onChanged: (v) => setState(() => _minutes = v),
                    ),
                  ),
                  const Divider(),
                  SettingRow(
                    title: S.t.overtime,
                    subtitle: S.t.overtimeExplain,
                    child: Stepper2(
                      value: _overtime,
                      max: 30,
                      format: (v) => '$v′',
                      onChanged: (v) => setState(() => _overtime = v),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (online) ...[
            SectionTitle(S.t.joinModeLabel),
            Card(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                child: Column(
                  children: [
                    RadioGroup<String>(
                      groupValue: _joinMode,
                      onChanged: (v) => setState(() => _joinMode = v!),
                      child: Column(
                        children: [
                          for (final (v, label) in [
                            ('open', S.t.joinOpen),
                            ('approval', S.t.joinApproval),
                            ('closedOnStart', S.t.joinClosedOnStart),
                          ])
                            RadioListTile<String>(
                              value: v,
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              title: Text(label),
                            ),
                        ],
                      ),
                    ),
                    const Divider(),
                    SettingRow(
                      title: S.t.playersShareQrLabel,
                      subtitle: S.t.playersShareQrBody,
                      child: Switch(value: _shareQr, onChanged: (v) => setState(() => _shareQr = v)),
                    ),
                  ],
                ),
              ),
            ),
          ],
          if (!elim) ...[
            const SizedBox(height: 12),
            Card(
              clipBehavior: Clip.antiAlias,
              child: ExpansionTile(
                key: const ValueKey('advanced'),
                shape: const Border(),
                collapsedShape: const Border(),
                leading: const Icon(Icons.tune_rounded),
                title: Text(S.t.advanced, style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(
                  '${S.t.scoring} · ${S.t.tiebreakersLabel}',
                  style: TextStyle(color: Z.muted, fontSize: 12.5),
                ),
                childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
                children: [
                  ScoringEditor(
                    winPoints: _winPts,
                    drawPoints: _drawPts,
                    tiebreakers: _tb,
                    onChanged: (w, d, tb) => setState(() {
                      _winPts = w;
                      _drawPts = d;
                      _tb = tb;
                    }),
                  ),
                  const Divider(),
                  SettingRow(
                    title: S.t.omwFloor,
                    subtitle: S.t.omwFloorExplain,
                    child: Stepper2(
                      value: _floor,
                      max: 50,
                      format: (v) => '$v%',
                      onChanged: (v) => setState(() => _floor = v),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton(
            onPressed: _name.text.trim().isEmpty ? null : _create,
            child: Text(n < 2 ? S.t.openAndGetCode : S.t.createWith(n)),
          ),
        ),
      ),
    );
  }

  Widget _boPicker(int v, ValueChanged<int> on) => SegmentedButton<int>(
    showSelectedIcon: false,
    style: const ButtonStyle(visualDensity: VisualDensity.compact),
    segments: const [
      ButtonSegment(value: 1, label: Text('BO1')),
      ButtonSegment(value: 3, label: Text('BO3')),
    ],
    selected: {v},
    onSelectionChanged: (s) => on(s.first),
  );

  void _create() {
    final t = Tournament(
      name: _name.text.trim(),
      format: _format,
      swissRounds: _rounds,
      autoRounds: !_roundsTouched,
      topCut: _top,
      swissBestOf: _swissBo,
      topBestOf: _topBo,
      thirdPlace: _third,
      roundMinutes: _minutes,
      overtimeMinutes: _overtime,
      joinMode: _joinMode,
      playersShareQr: _shareQr,
      winPoints: _winPts,
      drawPoints: _drawPts,
      tiebreakers: _tb,
      omwFloor: _floor / 100,
    );
    final seen = <String>{};
    for (final name in _names) {
      var nm = name;
      var k = 2;
      while (!seen.add(nm)) {
        nm = '$name ${k++}';
      }
      t.players.add(Player(id: newId(), name: nm));
    }
    Navigator.pop(context, t);
  }
}

/// Rounds an elimination bracket needs for [n] players.
int _elimRounds(int n) {
  var r = 0;
  for (var size = 1; size < n; size *= 2) {
    r++;
  }
  return r;
}

/// One of the three formats, with what it means.
class _FormatCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String body;
  final bool selected;
  final VoidCallback onTap;
  const _FormatCard({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: selected ? Z.blue.withValues(alpha: .12) : Z.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: selected ? Z.blue : Z.line, width: selected ? 1.5 : 1),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, color: selected ? Z.blue : Z.muted),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15.5,
                          color: selected ? Z.blue : Z.text,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(body, style: TextStyle(color: Z.muted, fontSize: 12.5, height: 1.35)),
                    ],
                  ),
                ),
                if (selected) Icon(Icons.check_circle_rounded, color: Z.blue, size: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
