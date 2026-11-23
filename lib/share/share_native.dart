import 'package:flutter/services.dart';

const _channel = MethodChannel('duelnetwork/share');

/// Opens the system share sheet; false when there is none.
Future<bool> shareText(String text) async {
  try {
    return await _channel.invokeMethod<bool>('text', text) ?? false;
  } on MissingPluginException {
    return false;
  } on PlatformException {
    return false;
  }
}
