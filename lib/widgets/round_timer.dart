import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../engine/models.dart';
import '../l10n.dart';
import '../state/app_state.dart';
import '../theme.dart';

/// Where the round clock is: regular time, then overtime, then over.
enum ClockPhase { main, overtime, over }

class ClockState {
  final ClockPhase phase;
  final int shownMs; // what the big digits show
  final bool running;
  const ClockState(this.phase, this.shownMs, this.running);
}

ClockState clockOf(Tournament t) {
  final running = t.timerEndMs != null;
  final rem = running
      ? t.timerEndMs! - DateTime.now().millisecondsSinceEpoch
      : (t.timerPausedMs ?? t.roundMinutes * 60000);
  final ot = t.overtimeMinutes * 60000;
  if (rem > 0) return ClockState(ClockPhase.main, rem, running);
  if (ot > 0 && rem > -ot) return ClockState(ClockPhase.overtime, ot + rem, running);
  return ClockState(ClockPhase.over, 0, running);
}

String fmtClock(int ms) {
  final s = (ms / 1000).ceil();
  return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
}

/// Sound + vibration when the clock crosses into overtime and when overtime
/// ends. It rings on the *crossing* only: the last phase seen per tournament
/// is remembered, so two clocks on screen (the card and the full-screen view),
/// pausing/resuming or +1 minute inside overtime, and reopening the app on a
/// clock that is already past its time never ring again.
class RoundAlarm {
  static final _lastPhase = <String, ClockPhase>{};
  static final _player = AudioPlayer();

  /// Records the phase and says whether this is a crossing worth ringing for.
  static bool shouldRing(String id, ClockPhase phase, bool running) {
    final prev = _lastPhase[id];
    _lastPhase[id] = phase;
    if (!running || prev == null || prev == phase) return false;
    return phase.index > prev.index;
  }

  @visibleForTesting
  static void reset() => _lastPhase.clear();

  static void check(Tournament t, ClockState c) {
    if (shouldRing(t.id, c.phase, c.running)) ring(long: c.phase == ClockPhase.over);
  }

  static Future<void> ring({bool long = false}) async {
    try {
      await _player.stop();
      // Alarm stream: heard even when media volume is down.
      await _player.setAudioContext(
        AudioContext(
          android: const AudioContextAndroid(
            contentType: AndroidContentType.sonification,
            usageType: AndroidUsageType.alarm,
            audioFocus: AndroidAudioFocus.gainTransientMayDuck,
          ),
        ),
      );
      await _player.play(AssetSource('sounds/alarm.wav'), volume: 1);
    } catch (_) {}
    for (var i = 0; i < (long ? 6 : 3); i++) {
      HapticFeedback.vibrate();
      await Future<void>.delayed(const Duration(milliseconds: 350));
    }
  }
}

/// Keeps the screen on while anyone needs it. A counter, so the full-screen
/// clock closing does not switch it off under a still-running round clock.
class KeepAwake {
  static int _holders = 0;

  @visibleForTesting
  static void Function(bool on) apply = (on) => on ? WakelockPlus.enable() : WakelockPlus.disable();

  static void acquire() {
    if (_holders++ == 0) apply(true);
  }

  static void release() {
    if (_holders == 0) return;
    if (--_holders == 0) apply(false);
  }
}

/// Round clock. The end time is stored on the tournament, so it survives
/// leaving the screen or closing the app. The screen stays on while it runs.
class RoundTimer extends StatefulWidget {
  final Tournament t;

  /// Players see the host's clock but can't run it, and it stays silent
  /// (their cue is the on-screen [TimeNotice]).
  final bool readOnly;
  const RoundTimer({super.key, required this.t, this.readOnly = false});

  @override
  State<RoundTimer> createState() => _RoundTimerState();
}

class _RoundTimerState extends State<RoundTimer> {
  Timer? _tick;
  bool _awake = false;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (!mounted) return;
      final c = clockOf(widget.t);
      if (!widget.readOnly) RoundAlarm.check(widget.t, c); // only the host's phone rings
      _keepAwake(c.running && c.phase != ClockPhase.over);
      if (c.running) setState(() {});
    });
  }

  void _keepAwake(bool on) {
    if (on == _awake) return;
    _awake = on;
    on ? KeepAwake.acquire() : KeepAwake.release();
  }

  @override
  void dispose() {
    _tick?.cancel();
    if (_awake) KeepAwake.release();
    super.dispose();
  }

  void _openBig() => Navigator.push(
    context,
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => _BigTimer(t: widget.t, readOnly: widget.readOnly),
    ),
  );

  Future<void> _setClock(AppState app, ClockState c) async {
    final ms = await setClockDialog(context, c.phase == ClockPhase.main ? c.shownMs : widget.t.roundMinutes * 60000);
    if (ms != null && mounted) app.setTimerRemaining(widget.t, ms);
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.t;
    final app = widget.readOnly ? null : context.read<AppState>();
    final c = clockOf(t);
    final (label, color, bg) = switch (c.phase) {
      ClockPhase.main => (
        c.running ? S.t.timeLeft : S.t.roundClock(t.roundMinutes, t.overtimeMinutes),
        c.running && c.shownMs < 5 * 60000 ? Z.amber : Z.text,
        Z.surface,
      ),
      ClockPhase.overtime => (S.t.overtimeLabel, Z.coral, Color.alphaBlend(Z.coral.withValues(alpha: .16), Z.surface)),
      ClockPhase.over => (S.t.timeUp, Z.danger, Color.alphaBlend(Z.danger.withValues(alpha: .16), Z.surface)),
    };

    return Card(
      color: bg,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
        child: Row(
          children: [
            Expanded(
              child: InkWell(
                key: const ValueKey('clock-digits'),
                borderRadius: BorderRadius.circular(8),
                // The host taps the time to set it by hand; players open the big clock.
                onTap: app == null ? _openBig : () => _setClock(app, c),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            label,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: c.phase == ClockPhase.main ? Z.muted : color,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        if (app != null) ...[
                          const SizedBox(width: 4),
                          Icon(Icons.edit_outlined, size: 13, color: Z.muted),
                        ],
                      ],
                    ),
                    Text(
                      c.phase == ClockPhase.over ? '0:00' : fmtClock(c.shownMs),
                      style: TextStyle(
                        fontFamily: Z.digits,
                        fontSize: 52,
                        height: 1.05,
                        fontWeight: FontWeight.w700,
                        color: color,
                        fontFeatures: Z.tabular,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            IconButton(tooltip: S.t.fullScreen, onPressed: _openBig, icon: const Icon(Icons.fullscreen)),
            if (app != null) ...[
              IconButton(
                tooltip: S.t.addMinute,
                onPressed: () => app.addTimerMinutes(t, 1),
                icon: const Icon(Icons.more_time),
              ),
              IconButton(tooltip: S.t.reset, onPressed: () => app.resetTimer(t), icon: const Icon(Icons.replay)),
              const SizedBox(width: 4),
              IconButton.filled(
                iconSize: 30,
                style: IconButton.styleFrom(
                  backgroundColor: Z.accent,
                  foregroundColor: Z.ink,
                  fixedSize: const Size(56, 56),
                ),
                onPressed: () => c.running ? app.pauseTimer(t) : app.startTimer(t),
                icon: Icon(c.running ? Icons.pause_rounded : Icons.play_arrow_rounded),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Full-screen clock for showing the room.
class _BigTimer extends StatefulWidget {
  final Tournament t;
  final bool readOnly;
  const _BigTimer({required this.t, this.readOnly = false});

  @override
  State<_BigTimer> createState() => _BigTimerState();
}

class _BigTimerState extends State<_BigTimer> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    KeepAwake.acquire();
    _tick = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (!mounted) return;
      if (!widget.readOnly) RoundAlarm.check(widget.t, clockOf(widget.t));
      setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    KeepAwake.release();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.t;
    final app = widget.readOnly ? null : context.watch<AppState>();
    final c = clockOf(t);
    final r = t.currentRound;
    final (bg, color, caption) = switch (c.phase) {
      ClockPhase.main => (
        Z.ink,
        Z.text,
        widget.readOnly ? S.t.roundClockHost : (c.running ? S.t.tapToPause : S.t.tapToStart),
      ),
      ClockPhase.overtime => (
        Color.alphaBlend(Z.coral.withValues(alpha: .16), Z.ink),
        Z.coral,
        S.t.overtimeCaption(t.overtimeMinutes),
      ),
      ClockPhase.over => (Color.alphaBlend(Z.danger.withValues(alpha: .16), Z.ink), Z.danger, S.t.timeUpCaption),
    };
    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(backgroundColor: Colors.transparent, title: Text(t.name)),
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: app == null ? null : () => c.running ? app.pauseTimer(t) : app.startTimer(t),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (r != null)
                Text(
                  r.stage == Stage.swiss ? S.t.round(r.number) : S.t.topCut,
                  style: TextStyle(fontSize: 26, color: Z.muted, fontWeight: FontWeight.w600),
                ),
              FittedBox(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Text(
                    c.phase == ClockPhase.over ? '0:00' : fmtClock(c.shownMs),
                    style: TextStyle(
                      fontFamily: Z.digits,
                      fontSize: 180,
                      fontWeight: FontWeight.w700,
                      color: color,
                      fontFeatures: Z.tabular,
                    ),
                  ),
                ),
              ),
              Text(
                caption,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 18, color: c.phase == ClockPhase.main ? Z.muted : color),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Asks the host for the time left (minutes + seconds), starting from [ms].
///
/// Each field opens with its value selected, so typing replaces it (typing
/// "20" over "45" used to give "4520"). Quick minute chips set mm:00, and the
/// line under the fields says exactly what will be saved.
Future<int?> setClockDialog(BuildContext context, int ms) {
  final total = (ms / 1000).ceil();
  TextEditingController ctl(String text) =>
      TextEditingController(text: text)..selection = TextSelection(baseOffset: 0, extentOffset: text.length);
  final min = ctl('${total ~/ 60}');
  final sec = ctl((total % 60).toString().padLeft(2, '0'));
  int? read() {
    final m = int.tryParse(min.text.trim()) ?? 0;
    final s = int.tryParse(sec.text.trim()) ?? 0;
    if (m < 0 || s < 0 || s > 59 || m > kMaxClockMinutes) return null;
    return (m * 60 + s) * 1000;
  }

  return showDialog<int>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        Widget field(TextEditingController c, String suffix, Key key) => SizedBox(
          width: 96,
          child: TextField(
            key: key,
            controller: c,
            autofocus: c == min,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(3)],
            textAlign: TextAlign.center,
            style: TextStyle(fontFamily: Z.digits, fontSize: 34, fontWeight: FontWeight.w700, fontFeatures: Z.tabular),
            decoration: InputDecoration(suffixText: suffix),
            onTap: () => c.selection = TextSelection(baseOffset: 0, extentOffset: c.text.length),
            onChanged: (_) => setState(() {}),
          ),
        );

        void quick(int m) => setState(() {
          min.text = '$m';
          sec.text = '00';
        });

        final v = read();
        return AlertDialog(
          title: Text(S.t.setClock),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(S.t.setClockBody, style: TextStyle(color: Z.muted)),
              const SizedBox(height: 12),
              Directionality(
                textDirection: TextDirection.ltr, // mm : ss reads left to right in every language
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    field(min, S.t.minutesShort, const ValueKey('clock-min')),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 8),
                      child: Text(':', style: TextStyle(fontSize: 30, fontWeight: FontWeight.w700)),
                    ),
                    field(sec, S.t.secondsShort, const ValueKey('clock-sec')),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                alignment: WrapAlignment.center,
                children: [
                  for (final m in const [5, 10, 15, 20, 30, 45, 50])
                    ActionChip(
                      key: ValueKey('clock-quick-$m'),
                      visualDensity: VisualDensity.compact,
                      label: Text('$m′', style: const TextStyle(fontFeatures: Z.tabular)),
                      onPressed: () => quick(m),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                key: const ValueKey('clock-preview'),
                v == null ? S.t.clockInvalid(kMaxClockMinutes) : S.t.clockWillShow(fmtClock(v)),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: v == null ? Z.danger : Z.muted,
                  fontFeatures: Z.tabular,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(S.t.cancel)),
            FilledButton(
              key: const ValueKey('clock-save'),
              onPressed: v == null
                  ? null
                  : () {
                      final now = read(); // the fields as they are when tapped
                      if (now != null) Navigator.pop(ctx, now);
                    },
              child: Text(S.t.save),
            ),
          ],
        );
      },
    ),
  );
}

/// The longest round clock the host can set by hand.
const kMaxClockMinutes = 180;
