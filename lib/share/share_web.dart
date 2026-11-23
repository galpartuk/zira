import 'dart:js_interop';
import 'dart:js_interop_unsafe';

/// Opens the browser's share sheet; false when the browser has none.
Future<bool> shareText(String text) async {
  final nav = globalContext['navigator'] as JSObject;
  if (!nav.has('share')) return false;
  final data = JSObject()..['text'] = text.toJS;
  try {
    await nav.callMethod<JSPromise<JSAny?>>('share'.toJS, data).toDart;
    return true;
  } catch (e) {
    // Closing the sheet without choosing is not a failure.
    return e.toString().contains('AbortError');
  }
}
