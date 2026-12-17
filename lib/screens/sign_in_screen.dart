import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../cloud/auth_service.dart';
import '../l10n.dart';
import '../state/join_link.dart';
import '../theme.dart';
import '../widgets/brand.dart';
import '../widgets/common.dart';

class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});
  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _pw = TextEditingController();
  bool _register = false;
  bool _busy = false;
  AuthService? _auth;

  @override
  void initState() {
    super.initState();
    _auth = context.read<AuthService?>();
    _auth?.addListener(_signedIn);
  }

  void _signedIn() {
    if (_auth?.user != null && mounted) Navigator.maybePop(context);
  }

  @override
  void dispose() {
    _auth?.removeListener(_signedIn);
    _name.dispose();
    _email.dispose();
    _pw.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() f) async {
    setState(() => _busy = true);
    try {
      await f();
    } on FirebaseAuthException catch (e) {
      if (mounted && !e.code.contains('cancel')) toast(context, S.t.authError(e.code));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = _auth!;
    return Scaffold(
      appBar: AppBar(title: Text(S.t.signIn), actions: const [LangButton()]),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const SizedBox(height: 8),
          const Center(child: BrandMark(size: 56, tile: true)),
          const SizedBox(height: 14),
          Text(
            S.t.appName,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            S.t.signInNeeded,
            textAlign: TextAlign.center,
            style: TextStyle(color: Z.muted),
          ),
          // Came from a join link / QR: say which event this is for.
          ValueListenableBuilder<String?>(
            valueListenable: pendingJoinCode,
            builder: (_, code, _) => code == null
                ? const SizedBox.shrink()
                : Container(
                    margin: const EdgeInsets.only(top: 16),
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                    decoration: BoxDecoration(
                      color: Color.alphaBlend(Z.blue.withValues(alpha: .14), Z.surface),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Z.blue.withValues(alpha: .5)),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.login_rounded, color: Z.blue),
                        const SizedBox(width: 12),
                        Expanded(child: Text(S.t.joiningWithCode(code))),
                      ],
                    ),
                  ),
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            onPressed: _busy ? null : () => _run(auth.signInGoogle),
            icon: _busy
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.login),
            label: Text(S.t.signInGoogle),
          ),
          const Padding(padding: EdgeInsets.symmetric(vertical: 16), child: Divider()),
          if (_register)
            TextField(
              controller: _name,
              decoration: InputDecoration(labelText: S.t.displayNameLabel),
            ),
          if (_register) const SizedBox(height: 10),
          TextField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.email],
            decoration: InputDecoration(labelText: S.t.email),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _pw,
            obscureText: true,
            autofillHints: const [AutofillHints.password],
            decoration: InputDecoration(labelText: S.t.password),
          ),
          const SizedBox(height: 16),
          // Secondary to Google (most players' way in), so outlined.
          OutlinedButton(
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(50)),
            onPressed: _busy
                ? null
                : () => _run(
                    () => _register
                        ? auth.register(_name.text, _email.text, _pw.text)
                        : auth.signInEmail(_email.text, _pw.text),
                  ),
            child: Text(_register ? S.t.register : S.t.signIn),
          ),
          TextButton(
            onPressed: () => setState(() => _register = !_register),
            child: Text(_register ? S.t.haveAccount : S.t.noAccount),
          ),
          if (!_register)
            TextButton(
              onPressed: () => _run(() async {
                await auth.resetPassword(_email.text);
                if (context.mounted) toast(context, S.t.resetSent);
              }),
              child: Text(S.t.forgotPassword),
            ),
        ],
      ),
    );
  }
}
