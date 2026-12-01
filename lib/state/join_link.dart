import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';

import '../cloud/join_codes.dart';

/// Join links look like https://duel-network.web.app/join/ABC234. On Android
/// they open the app when it is installed (verified App Links, see
/// web/.well-known/assetlinks.json); otherwise the browser opens the web app,
/// which reads the same path.
const joinLinkBase = 'https://duel-network.web.app/join/';

String joinLink(String code) => '$joinLinkBase$code';

/// The join code in [uri], or null when it isn't a join link.
String? joinCodeFromUri(Uri uri) {
  final seg = uri.pathSegments.where((s) => s.isNotEmpty).toList();
  String? raw;
  if (seg.length >= 2 && seg[0] == 'join') raw = seg[1];
  raw ??= uri.queryParameters['join'];
  if (raw == null) return null;
  final code = raw.trim().toUpperCase();
  if (code.length != 6 || code.split('').any((c) => !joinCodeAlphabet.contains(c))) return null;
  return code;
}

/// The join code in a scanned QR: a join link, or the bare 6-letter code.
String? joinCodeFromText(String text) {
  final t = text.trim();
  final uri = Uri.tryParse(t);
  final fromLink = uri == null ? null : joinCodeFromUri(uri);
  if (fromLink != null) return fromLink;
  return joinCodeFromUri(Uri(path: '/join/$t'));
}

/// A code that came in through a link and hasn't been put in the join box yet.
/// The join card takes it (and clears it) as soon as it is on screen, so a
/// link that arrives before sign-in waits until the player is signed in.
final pendingJoinCode = ValueNotifier<String?>(null);

StreamSubscription<Uri>? _sub;

/// Starts listening for join links: the one that opened the app (or the web
/// page's own address) and, on Android, links that arrive while it runs.
Future<void> listenForJoinLinks() async {
  void take(Uri? uri) {
    final code = uri == null ? null : joinCodeFromUri(uri);
    if (code != null) pendingJoinCode.value = code;
  }

  if (kIsWeb) {
    take(Uri.base);
    return;
  }
  try {
    final links = AppLinks();
    take(await links.getInitialLink());
    _sub ??= links.uriLinkStream.listen(take, onError: (_) {});
  } catch (e) {
    debugPrint('join links unavailable: $e');
  }
}
