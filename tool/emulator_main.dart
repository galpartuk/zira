// The app against the local Firebase emulators, for multi-user checks in one
// browser. Never shipped (the release builds use lib/main.dart).
//   flutter build web -t tool/emulator_main.dart -o <dir outside build/web>
//   http://dana.localhost:<port>/?u=Dana  -> every subdomain is its own session
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:zira/cloud/auth_service.dart';
import 'package:zira/l10n.dart';
import 'package:zira/main.dart';
import 'package:zira/state/app_state.dart';
import 'package:zira/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: const FirebaseOptions(
      apiKey: 'demo',
      appId: '1:1:web:1',
      messagingSenderId: '1',
      projectId: 'demo-zira',
      authDomain: 'localhost',
    ),
  );
  final db = FirebaseFirestore.instance..useFirestoreEmulator('127.0.0.1', 8080);
  final fa = FirebaseAuth.instance;
  await fa.useAuthEmulator('127.0.0.1', 9099);
  await Looks.instance.load();
  await Lang.instance.load();
  Lang.instance.code = Uri.base.queryParameters['lang'] ?? 'en';
  final auth = AuthService(fa, db);
  final name = Uri.base.queryParameters['u'] ?? 'Tester';
  if (fa.currentUser == null) {
    final email = '${name.toLowerCase()}@example.test';
    const pw = 'emulator-only'; // exists only inside the local emulator
    try {
      await auth.register(name, email, pw);
    } on FirebaseAuthException {
      await auth.signInEmail(email, pw);
    }
  }
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AppState()),
        ChangeNotifierProvider<AuthService?>.value(value: auth),
        Provider<FirebaseFirestore?>.value(value: db),
      ],
      child: const ZiraApp(online: true),
    ),
  );
}
