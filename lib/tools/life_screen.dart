import 'package:flutter/material.dart';

import '../l10n.dart';
import '../theme.dart';

/// Life totals for two players (for games that count life). The top half is
/// turned around for the player across the table. Tap the number to type an
/// amount (a calculator), or use −1 / +1.
class LifeScreen extends StatefulWidget {
  const LifeScreen({super.key});

  @override
  State<LifeScreen> createState() => _LifeScreenState();
}

class _LifeScreenState extends State<LifeScreen> {
  static int _start = 20; // kept while the app runs
  late final List<int> _life = [_start, _start];
  final List<List<int>> _log = [[], []];

  void _change(int who, int by) {
    if (by == 0) return;
    setState(() {
      _life[who] += by;
      _log[who].add(by);
    });
  }

  void _reset(int start) {
    setState(() {
      _start = start;
      _life[0] = _life[1] = start;
      _log[0].clear();
      _log[1].clear();
    });
  }

  Future<void> _settings() async {
    var v = _start;
    final res = await showDialog<int>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, set) => AlertDialog(
          title: Text(S.t.startingLife),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final p in [8, 10, 20, 30, 40, 8000])
                    ChoiceChip(label: Text('$p'), selected: v == p, onSelected: (_) => set(() => v = p)),
                ],
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: ValueKey(v),
                initialValue: '$v',
                keyboardType: TextInputType.number,
                textAlign: TextAlign.center,
                onChanged: (s) => v = int.tryParse(s) ?? v,
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: Text(S.t.cancel)),
            FilledButton(onPressed: () => Navigator.pop(context, v), child: Text(S.t.resetLife)),
          ],
        ),
      ),
    );
    if (res != null && res > 0) _reset(res);
  }

  Future<void> _calc(int who) async {
    final by = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (_) => _Keypad(current: _life[who]),
    );
    if (by != null) _change(who, by);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(S.t.lifeCounter),
        actions: [
          IconButton(
            tooltip: S.t.resetLife,
            icon: const Icon(Icons.restart_alt_rounded),
            onPressed: () => _reset(_start),
          ),
          IconButton(tooltip: S.t.startingLife, icon: const Icon(Icons.tune_rounded), onPressed: _settings),
        ],
      ),
      body: Column(
        children: [
          Expanded(child: RotatedBox(quarterTurns: 2, child: _half(1, Z.coral))),
          Container(height: 2, color: Z.line),
          Expanded(child: _half(0, Z.blue)),
        ],
      ),
    );
  }

  Widget _half(int who, Color color) {
    final log = _log[who];
    return Container(
      color: color.withValues(alpha: .07),
      child: Stack(
        children: [
          Row(
            children: [
              _side(Icons.remove_rounded, () => _change(who, -1), key: ValueKey('minus-$who')),
              Expanded(
                child: InkWell(
                  key: ValueKey('life-$who'),
                  onTap: () => _calc(who),
                  child: Center(
                    child: FittedBox(
                      child: Text(
                        '${_life[who]}',
                        style: TextStyle(
                          fontFamily: Z.digits,
                          fontWeight: FontWeight.w700,
                          fontSize: 110,
                          color: color,
                          height: 1,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              _side(Icons.add_rounded, () => _change(who, 1), key: ValueKey('plus-$who')),
            ],
          ),
          if (log.isNotEmpty)
            PositionedDirectional(
              start: 0,
              end: 0,
              bottom: 10,
              child: Text(
                log.reversed.take(6).map((d) => d > 0 ? '+$d' : '$d').join('   '),
                textAlign: TextAlign.center,
                style: TextStyle(color: Z.muted, fontFeatures: Z.tabular),
              ),
            ),
        ],
      ),
    );
  }

  Widget _side(IconData icon, VoidCallback onTap, {Key? key}) => SizedBox(
    width: 84,
    child: InkWell(
      key: key,
      onTap: onTap,
      child: Center(child: Icon(icon, size: 40, color: Z.muted)),
    ),
  );
}

/// Type an amount, then take it off or add it.
class _Keypad extends StatefulWidget {
  final int current;
  const _Keypad({required this.current});

  @override
  State<_Keypad> createState() => _KeypadState();
}

class _KeypadState extends State<_Keypad> {
  String _v = '';

  int get _n => int.tryParse(_v) ?? 0;

  @override
  Widget build(BuildContext context) {
    Widget key(String label, VoidCallback onTap, {Color? color}) => Expanded(
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: SizedBox(
          height: 56,
          child: FilledButton.tonal(
            key: ValueKey('key-$label'),
            style: FilledButton.styleFrom(backgroundColor: color ?? Z.raised),
            onPressed: onTap,
            child: Text(label, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
          ),
        ),
      ),
    );
    void type(String d) => setState(() => _v = (_v + d).length > 6 ? _v : _v + d);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(S.t.lifeAmount, style: TextStyle(color: Z.muted)),
            Text(
              _v.isEmpty ? '0' : _v,
              style: const TextStyle(fontFamily: Z.digits, fontWeight: FontWeight.w700, fontSize: 48),
            ),
            if (_n > 0)
              Text(
                '${widget.current} → ${widget.current - _n}  /  ${widget.current + _n}',
                style: TextStyle(color: Z.muted, fontFeatures: Z.tabular),
              ),
            const SizedBox(height: 8),
            for (final row in [
              ['7', '8', '9'],
              ['4', '5', '6'],
              ['1', '2', '3'],
            ])
              Row(children: [for (final d in row) key(d, () => type(d))]),
            Row(
              children: [
                key('C', () => setState(() => _v = '')),
                key('0', () => type('0')),
                key('00', () => type('00')),
              ],
            ),
            Row(
              children: [
                key('−', _n == 0 ? () {} : () => Navigator.pop(context, -_n), color: Z.coral.withValues(alpha: .35)),
                key('+', _n == 0 ? () {} : () => Navigator.pop(context, _n), color: Z.win.withValues(alpha: .35)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
