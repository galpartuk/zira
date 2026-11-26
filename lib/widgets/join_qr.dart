import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../l10n.dart';
import '../state/join_link.dart';
import '../theme.dart';

/// Shows a big QR code of the tournament's join link, for a friend standing
/// next to you. Black on white in both looks so every camera reads it.
Future<void> showJoinQr(BuildContext context, {required String name, required String code}) {
  return showDialog<void>(
    context: context,
    builder: (context) => Dialog(
      insetPadding: const EdgeInsets.all(20),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(S.t.qrTitle, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
            const SizedBox(height: 2),
            Text(
              name,
              textAlign: TextAlign.center,
              style: TextStyle(color: Z.muted, fontSize: 14),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
              child: QrImageView(
                key: const ValueKey('join-qr'),
                data: joinLink(code),
                size: 240,
                backgroundColor: Colors.white,
                eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square, color: Colors.black),
                dataModuleStyle: const QrDataModuleStyle(
                  dataModuleShape: QrDataModuleShape.square,
                  color: Colors.black,
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              code,
              style: const TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w700,
                letterSpacing: 5,
                fontFeatures: Z.tabular,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              S.t.qrBody,
              textAlign: TextAlign.center,
              style: TextStyle(color: Z.muted, fontSize: 13),
            ),
            const SizedBox(height: 6),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton(onPressed: () => Navigator.pop(context), child: Text(S.t.close)),
            ),
          ],
        ),
      ),
    ),
  );
}
