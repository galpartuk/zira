// The host's phone keeps hosting in the background while an event runs.
import 'package:flutter_test/flutter_test.dart';
import 'package:zira/engine/models.dart';
import 'package:zira/engine/online.dart';
import 'package:zira/state/app_state.dart';
import 'package:zira/state/host_background.dart';

class MemoryStore implements TournamentStore {
  @override
  Future<List<Tournament>> load() async => [];
  @override
  Future<void> saveAll(List<Tournament> ts) async {}
  @override
  Future<void> delete(Tournament t) async {}
}

class FakeRunner implements BackgroundRunner {
  final calls = <String>[];
  @override
  Future<void> start(String title, String text) async => calls.add('start $title');
  @override
  Future<void> update(String title, String text) async => calls.add('update $title');
  @override
  Future<void> stop() async => calls.add('stop');
}

Tournament event(String name, {bool started = true, bool finished = false}) {
  final t = Tournament(
    name: name,
    players: [
      Player(id: 'a', name: 'A'),
      Player(id: 'b', name: 'B'),
    ],
  );
  if (started) {
    t.rounds.add(
      Round(
        number: 1,
        stage: Stage.swiss,
        matches: [Match(id: 'm1', table: 1, p1: 'a', p2: 'b')],
      ),
    );
  }
  return t..finished = finished;
}

Future<AppState> appWith(List<Tournament> ts) async {
  final app = AppState(store: MemoryStore());
  await app.load();
  for (final t in ts) {
    app.add(t);
  }
  return app;
}

void main() {
  test('runningEvent: unstarted or finished events do not count', () {
    expect(runningEvent([event('A', started: false), event('B', finished: true)]), isNull);
    expect(runningEvent([event('A', started: false), event('C')])!.name, 'C');
  });

  test('runningEvent: an event left untouched for over 12 hours is not running', () {
    final now = DateTime(2026, 12, 17, 20);
    final old = event('Old');
    final stale = Tournament.fromJson({
      ...old.toJson(),
      'created': now.subtract(const Duration(days: 2)).millisecondsSinceEpoch,
    });
    expect(runningEvent([stale], now: now), isNull);
    stale.rounds.last.sentMs = now.subtract(const Duration(hours: 1)).millisecondsSinceEpoch;
    expect(runningEvent([stale], now: now)!.name, 'Old', reason: 'a round sent an hour ago = still running');
  });

  test('starts when an event starts, stops when it finishes', () async {
    final t = event('Friday', started: false);
    final app = await appWith([t]);
    final r = FakeRunner();
    final bg = HostBackground(app, r);
    expect(r.calls, isEmpty);
    t.rounds.add(Round(number: 1, stage: Stage.swiss, matches: []));
    app.changed();
    t.finished = true;
    app.changed();
    expect(r.calls, [startsWith('start'), 'stop']);
    bg.dispose();
  });

  test('no event, nothing runs; no second start while running', () async {
    final app = await appWith([event('Friday')]);
    final r = FakeRunner();
    final bg = HostBackground(app, r);
    app.changed();
    app.changed();
    expect(r.calls.where((c) => c.startsWith('start')).length, 1);
    bg.dispose();
    final idle = FakeRunner();
    HostBackground(await appWith([]), idle).dispose();
    expect(idle.calls, isEmpty);
  });

  test('dispose stops a running service', () async {
    final r = FakeRunner();
    HostBackground(await appWith([event('Friday')]), r).dispose();
    expect(r.calls.last, 'stop');
  });
}
