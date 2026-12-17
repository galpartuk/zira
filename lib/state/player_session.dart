import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../cloud/claims.dart';
import '../cloud/join_codes.dart';
import '../engine/models.dart';
import '../engine/online.dart';

enum JoinResult { ok, requested, badCode, closed, removed, dropped }

Future<(JoinResult, String?)> joinWithCode(
  FirebaseFirestore db, {
  required String uid,
  required String name,
  required String code,
}) async {
  final tid = await lookupJoinCode(db, code);
  if (tid == null) return (JoinResult.badCode, null);
  final doc = (await db.doc('tournaments/$tid').get()).data();
  if (doc == null) return (JoinResult.badCode, null);
  final mine = (await db.doc('tournaments/$tid/entries/$uid').get()).data();
  if (mine?['status'] == 'removed') return (JoinResult.removed, null);
  if (mine?['status'] == 'joined') return (JoinResult.ok, tid);
  if (mine?['status'] == 'requested') return (JoinResult.requested, tid); // still waiting: just open it
  if (mine?['status'] == 'dropped') return (JoinResult.dropped, tid);
  final mode = doc['joinMode'] as String? ?? 'open';
  final status = doc['status'] as String? ?? 'registration';
  if (status == 'finished' || doc['acceptsPlayers'] == false || (mode == 'closedOnStart' && status != 'registration')) {
    return (JoinResult.closed, null);
  }
  final approval = mode == 'approval';
  await writeEntry(
    db,
    tid,
    Entry(uid: uid, displayName: name, status: approval ? EntryStatus.requested : EntryStatus.joined),
  );
  return (approval ? JoinResult.requested : JoinResult.ok, tid);
}

Stream<List<({String tid, String name, String status, Tournament? t})>> joinedTournaments(
  FirebaseFirestore db,
  String uid,
) => db
    .collection('tournaments')
    .where('memberUids', arrayContains: uid)
    .snapshots()
    .map(
      (s) => [
        for (final d in s.docs)
          if (d.data()['hostUid'] != uid)
            (
              tid: d.id,
              name: d.data()['name'] as String? ?? '?',
              status: d.data()['status'] as String? ?? '',
              t: _published(d.data()['data']),
            ),
      ],
    );

/// The published tournament inside a tournament document, when it can be read.
Tournament? _published(Object? data) {
  if (data is! Map) return null;
  try {
    return Tournament.fromJson(Map<String, dynamic>.from(data));
  } catch (_) {
    return null;
  }
}

/// One tournament as a player sees it, live.
class PlayerSession extends ChangeNotifier {
  final FirebaseFirestore db;
  final String tid;
  final String uid;

  Tournament? t;
  String? hostUid;

  /// The host deleted the tournament.
  bool gone = false;

  /// What's shown comes from the phone's cache and the server hasn't answered
  /// for a while: no connection now. Debounced, because a cached tournament
  /// always shows from the cache for a moment before the server confirms it.
  bool offline = false;
  Timer? _offlineTimer;

  /// How long data may come only from the cache before [offline] is set.
  static Duration offlineAfter = const Duration(seconds: 3);

  void _fromCache(bool cached) {
    if (!cached) {
      _offlineTimer?.cancel();
      _offlineTimer = null;
      offline = false;
      return;
    }
    if (offline || _offlineTimer != null) return;
    _offlineTimer = Timer(offlineAfter, () {
      _offlineTimer = null;
      if (_disposed) return;
      offline = true;
      notifyListeners();
    });
  }

  /// The tournament could not be read at all (refused, or no network on the
  /// first read). The screen offers to try again.
  bool failed = false;
  EntryStatus? myStatus;
  List<Claim> _claims = [];

  Tournament? _viewOf;
  List<Claim>? _viewClaims;
  Tournament? _view;

  /// What the player screens show: [t] plus results the players already agreed
  /// on that the host's phone hasn't recorded yet ([withAgreedResults]).
  Tournament? get view {
    final base = t;
    if (base == null) return null;
    if (!identical(base, _viewOf) || !identical(_claims, _viewClaims)) {
      _viewOf = base;
      _viewClaims = _claims;
      _view = withAgreedResults(base, _claims);
    }
    return _view;
  }

  final _subs = <StreamSubscription>[];

  PlayerSession(this.db, this.tid, this.uid) {
    _listen();
  }

  void _listen() {
    final ref = db.doc('tournaments/$tid');
    _subs
      ..add(
        ref
            .snapshots(includeMetadataChanges: true)
            .listen(
              (s) {
                failed = false;
                _fromCache(s.metadata.isFromCache);
                final d = s.data();
                if (d == null) {
                  gone = s.metadata.isFromCache == false;
                  notifyListeners();
                  return;
                }
                gone = false;
                hostUid = d['hostUid'] as String?;
                t = Tournament.fromJson(Map<String, dynamic>.from(d['data'] as Map));
                final members = (d['memberUids'] as List?)?.cast<String>() ?? const <String>[];
                if (members.contains(uid)) _listenClaims();
                notifyListeners();
              },
              onError: (Object e) {
                debugPrint('tournament $tid: $e');
                if (t == null) failed = true;
                notifyListeners();
              },
            ),
      )
      ..add(
        ref.collection('entries').doc(uid).snapshots().listen((s) {
          final d = s.data();
          myStatus = d == null ? null : Entry.fromJson(uid, d).status;
          notifyListeners();
        }, onError: (Object e) => debugPrint('entry $tid: $e')),
      );
  }

  /// After [failed]: listen again from scratch.
  void retry() {
    for (final s in _subs) {
      s.cancel();
    }
    _subs.clear();
    failed = false;
    notifyListeners();
    _listen();
  }

  StreamSubscription? _claimsSub;
  bool _disposed = false;

  /// Delay before listening again after the server refused.
  static Duration retryDelay = const Duration(seconds: 3);

  /// True while reports are being received. The rules only allow it once the
  /// host has made me a member, a moment after I join; a listener started
  /// before that is refused and dead for good, hence the wait and the retry.
  bool get listeningToClaims => _claimsSub != null;

  void _listenClaims() {
    if (_claimsSub != null || _disposed) return;
    _claimsSub = db
        .collection('tournaments/$tid/claims')
        .snapshots()
        .listen(
          (s) {
            _claims = [for (final d in s.docs) Claim.fromJson(d.data())];
            notifyListeners();
          },
          onError: (Object e) {
            debugPrint('claims $tid: $e');
            _claimsSub?.cancel();
            _claimsSub = null;
            Future.delayed(retryDelay, () {
              if (!_disposed && t != null) _listenClaims();
            });
          },
        );
  }

  Player? get me {
    for (final p in t?.players ?? const <Player>[]) {
      if (p.uid == uid) return p;
    }
    return null;
  }

  Round? get myRound => t?.currentRound;

  Match? get myMatch {
    final p = me;
    final r = myRound;
    if (p == null || r == null) return null;
    for (final m in r.matches) {
      if (m.involves(p.id)) return m;
    }
    return null;
  }

  ClaimState get myState {
    final m = myMatch;
    if (t == null || m == null) return const NoClaims();
    return resolveClaims(t!, m, _claims);
  }

  Future<void> report(MatchResult r) async {
    final m = myMatch;
    if (m == null || m.isBye || m.result != null) return;
    await writeClaim(db, tid, Claim(matchId: m.id, uid: uid, result: r, atMs: DateTime.now().millisecondsSinceEpoch));
  }

  /// "Confirm" = report exactly what the opponent reported.
  Future<void> confirm() async {
    final s = myState;
    if (s is Pending && s.by.uid != uid) await report(s.by.result);
  }

  Future<void> drop() => setEntryStatus(db, tid, uid, EntryStatus.dropped);

  @override
  void dispose() {
    _disposed = true;
    _offlineTimer?.cancel();
    _claimsSub?.cancel();
    for (final s in _subs) {
      s.cancel();
    }
    super.dispose();
  }
}
